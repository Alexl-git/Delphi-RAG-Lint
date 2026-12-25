unit DLT.T4fs11.MarkerSpan;

/// <summary>Twin of run_marker_span.ps1: a `dl:ok` marker is honoured anywhere in the finding's STATEMENT SPAN (not only on its anchor line), the span is bounded (an unmarked statement still fires), review-marker-unused does not call a span marker dead, and `allow --fix-line` (the writer) round-trips with the checker.</summary>
/// <remarks>Twin of run_marker_span.ps1. 16 checks as the runner, same order and conditions (lint on the fixture, index + lint-all, the allow round trip on a one-unit project). Hermetic: every engine call is a spawned process on a scratch folder / scratch DB; no real DB is touched. Category t4fs11.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_marker_span.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs11')]
  TDLT4fs11MarkerSpanTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1MarkerSpanCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  NeedleWrapEnd = ''' [%d]'', [I]); // dl:ok concat-in-loop';
  CrLf = #13#10;
  IdLines = 'all four fixture lines located';
  IdWrapSupp = 'wrapped statement (anchor <*>, marker <*>) is suppressed';
  IdSingleSupp = 'single-line statement (line <*>) is suppressed';
  IdUnmarkedFires = 'unmarked statement (line <*>) STILL fires';
  IdOneSurvives = 'exactly one finding survives';
  IdIndexed = 'fixture indexed';
  IdWrapNotUnused = 'the wrapped statement''s marker (line <*>) is NOT called unused';
  IdAnchorNotUnused = 'nor is the anchor line (<*>)';
  IdSingleNotUnused = 'nor the single-line marker (<*>)';
  IdDeadUnused = 'a genuinely dead marker (line <*>) IS still reported unused';
  IdOneUnused = 'exactly one marker is reported unused';
  IdRtFires = 'the wrapped concat fires before annotation';
  IdRtWrapped = 'the fixture really is a WRAPPED statement (anchor line has no ";")';
  IdRtSupp = 'after allow --fix-line <reported line>, the finding is SUPPRESSED';
  IdRtNoUnused = 'and no review-marker-unused appeared';
  IdRtNoStale = 'and no review-marker-stale appeared';
  FixtureLines: array[0..30] of string = (
    'unit MarkerSpan;', '', 'interface', '', 'procedure P;', '', 'implementation', '', 'uses', '  System.SysUtils;', '',
    'procedure P;', 'var', '  I: Integer;', '  S: string;', 'begin', '  S := '''';', '  for I := 0 to 999 do', '  begin',
    '    S := S + Format(', '      '' [%d]'', [I]); // dl:ok concat-in-loop', '  end;', '  for I := 0 to 999 do', '  begin',
    '    S := S + IntToStr(I); // dl:ok concat-in-loop', '  end;', '  for I := 0 to 999 do', '  begin', '    S := S + Trim(S);',
    '  end;', '  Writeln(S); // dl:ok bare-except');
  FixtureTail: array[0..2] of string = ('end;', '', 'end.');
  RtUnit: array[0..21] of string = (
    'unit uRt;', '', 'interface', '', 'procedure Build(const AItems: array of string; out AOut: string);', '', 'implementation', '',
    'uses', '  System.SysUtils;', '', 'procedure Build(const AItems: array of string; out AOut: string);', 'var', '  I  : Integer;',
    '  Str: string ;', 'begin', '  Str := '''';', '  for I := Low(AItems) to High(AItems) do',
    '    Str := Str + Format(', '      '' [%d] item: %s'', [I, AItems[I]]);', '  AOut := Str;', 'end;');
  RtTail: array[0..1] of string = ('', 'end.');

function JoinLines(const pHead, pTail: array of string): string;
begin
  var B: TStringBuilder:= TStringBuilder.Create;
  try
    for var L: string in pHead do
      B.Append(L).Append(CrLf);
    for var L: string in pTail do
      B.Append(L).Append(CrLf);
    Result:= B.ToString;
  finally
    B.Free;
  end;
end;

{ The sorted distinct line numbers of the findings of one rule in engine output (the runner's -match ':(\d+):\d+\s+\[\w+\]\s+<rule>:'). }
function RuleLines(const pText, pRule: string): TArray<Integer>;
begin
  var Seen: TList<Integer>:= TList<Integer>.Create;
  try
    var Rx: string:= ':(\d+):\d+\s+\[\w+\]\s+' + pRule + ':';
    for var Ln: string in pText.Replace(#13, '').Split([#10]) do
    begin
      var M: TMatch:= TRegEx.Match(Ln, Rx);
      if M.Success then
      begin
        var N: Integer:= StrToInt(M.Groups[1].Value);
        if not Seen.Contains(N) then
          Seen.Add(N);
      end;
    end;
    Seen.Sort;
    Result:= Seen.ToArray;
  finally
    Seen.Free;
  end;
end;

function Contains(const pList: TArray<Integer>; pN: Integer): Boolean;
begin
  Result:= False;
  for var X: Integer in pList do
    if X = pN then
      Exit(True);
end;

function Show(const pList: TArray<Integer>): string;
begin
  Result:= '';
  for var X: Integer in pList do
    Result:= Result + (if Result = '' then '' else ', ') + IntToStr(X);
end;

{ The runner's LineOf: 1-based number of the first line whose trimmed text equals pNeedle, else -1. }
function LineOf(const pLines: TArray<string>; const pNeedle: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if Trim(pLines[I]) = pNeedle then
      Exit(I + 1);
end;

function LintAll(pFx: TC4Fx; const pDb: string): string;
begin
  Result:= TT3.Go(pFx, ['lint-all', '--output', pFx.P('lintall.txt'), '--db', pDb]).Both;
end;

procedure TDLT4fs11MarkerSpanTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs11-markerspan');
  try
    var Fixture: string:= Fx.P('MarkerSpan.pas');
    Fx.Put('MarkerSpan.pas', JoinLines(FixtureLines, FixtureTail));
    var Lines: TArray<string>:= TFile.ReadAllLines(Fixture);
    var LnWrapStart: Integer:= LineOf(Lines, 'S := S + Format(');
    var LnWrapEnd: Integer:= LineOf(Lines, NeedleWrapEnd);
    var LnSingle: Integer:= LineOf(Lines, 'S := S + IntToStr(I); // dl:ok concat-in-loop');
    var LnUnmarked: Integer:= LineOf(Lines, 'S := S + Trim(S);');
    FRec.Add(IdLines, not ((LnWrapStart = -1) or (LnWrapEnd = -1) or (LnSingle = -1) or (LnUnmarked = -1)),
      Format('wrap %d-%d, single %d, unmarked %d', [LnWrapStart, LnWrapEnd, LnSingle, LnUnmarked]));

    var Concat: TArray<Integer>:= RuleLines(TT3.Go(Fx, ['lint', Fixture]).StdOut, 'concat-in-loop');
    FRec.Add(IdWrapSupp, not Contains(Concat, LnWrapStart), 'fired on: ' + Show(Concat));
    FRec.Add(IdSingleSupp, not Contains(Concat, LnSingle), 'fired on: ' + Show(Concat));
    FRec.Add(IdUnmarkedFires, Contains(Concat, LnUnmarked), 'fired on: ' + Show(Concat));
    FRec.Add(IdOneSurvives, Length(Concat) = 1, 'got: ' + Show(Concat));

    var Db: string:= TT4fDb.Guard(Fx.P('MarkerSpan.sqlite'));
    TT3.Go(Fx, ['index', Fx.Work, '--db', Db]);
    FRec.Add(IdIndexed, TFile.Exists(Db), Db);

    var Unused: TArray<Integer>:= RuleLines(LintAll(Fx, Db), 'review-marker-unused');
    var LnBareExcept: Integer:= LineOf(Lines, 'Writeln(S); // dl:ok bare-except');
    FRec.Add(IdWrapNotUnused, not Contains(Unused, LnWrapEnd), 'unused on: ' + Show(Unused));
    FRec.Add(IdAnchorNotUnused, not Contains(Unused, LnWrapStart), 'unused on: ' + Show(Unused));
    FRec.Add(IdSingleNotUnused, not Contains(Unused, LnSingle), 'unused on: ' + Show(Unused));
    FRec.Add(IdDeadUnused, Contains(Unused, LnBareExcept), 'bare-except is marked on a line with no such finding; unused on: ' + Show(Unused));
    FRec.Add(IdOneUnused, Length(Unused) = 1, 'got: ' + Show(Unused));

    var RtDir: string:= Fx.P('roundtrip');
    TDirectory.CreateDirectory(TPath.Combine(RtDir, '_D-RAG'));
    var RtPas: string:= TPath.Combine(RtDir, 'uRt.pas');
    Fx.Put('roundtrip\uRt.pas', JoinLines(RtUnit, RtTail));
    Fx.Put('roundtrip\App.dpr', JoinLines(['program App;', 'uses', '  uRt in ''uRt.pas'';', 'begin', 'end.'], []));
    var RtDpr: string:= TPath.Combine(RtDir, 'App.dpr');
    var RtDb: string:= TT4fDb.Guard(TPath.Combine(RtDir, '_D-RAG\App.sqlite'));
    TT3.Go(Fx, ['index', '--project', RtDpr, '--db', RtDb]);

    var RtConcat: TArray<Integer>:= RuleLines(LintAll(Fx, RtDb), 'concat-in-loop');
    FRec.Add(IdRtFires, Length(RtConcat) = 1, 'got: ' + Show(RtConcat));
    var RtLine: Integer:= (if Length(RtConcat) >= 1 then RtConcat[0] else 0);
    var RtSrc: TArray<string>:= TFile.ReadAllLines(RtPas);
    FRec.Add(IdRtWrapped, (RtLine > 0) and not TRegEx.IsMatch(RtSrc[RtLine - 1], ';\s*$'),
      'line ' + IntToStr(RtLine) + ' -- if this ends the statement the round trip is trivial');

    TT3.Go(Fx, ['allow', RtPas, '--fix-line', IntToStr(RtLine), '--fix-rule', 'concat-in-loop', '--apply']);
    TT3.Go(Fx, ['index', '--project', RtDpr, '--db', RtDb]);
    FRec.Add(IdRtSupp, Length(RuleLines(LintAll(Fx, RtDb), 'concat-in-loop')) = 0,
      'the marker the writer produced is not one the checker accepts -- writer and checker disagree again');
    FRec.Add(IdRtNoUnused, Length(RuleLines(LintAll(Fx, RtDb), 'review-marker-unused')) = 0,
      'the marker landed somewhere the checker does not associate with the finding');
    FRec.Add(IdRtNoStale, Length(RuleLines(LintAll(Fx, RtDb), 'review-marker-stale')) = 0,
      'the hash the writer recorded is not the hash the checker computes');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs11MarkerSpanTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs11MarkerSpanTest.T1MarkerSpanCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1MarkerSpanCheck', [IdLines, IdWrapSupp, IdSingleSupp, IdUnmarkedFires, IdOneSurvives, IdIndexed, IdWrapNotUnused,
    IdAnchorNotUnused, IdSingleNotUnused, IdDeadUnused, IdOneUnused, IdRtFires, IdRtWrapped, IdRtSupp, IdRtNoUnused, IdRtNoStale]);
  TDUnitX.RegisterTestFixture(TDLT4fs11MarkerSpanTest);

end.
