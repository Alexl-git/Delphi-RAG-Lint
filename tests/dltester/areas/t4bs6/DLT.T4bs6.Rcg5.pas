unit DLT.T4bs6.Rcg5;

/// <summary>Twin of run_v167_RCG5.ps1 (DTEST4B slice 6, 1.68): taint-format-string (CWE-134), taint-open-redirect (CWE-601) and taint-regex-injection (CWE-1333) over the built-in rules\taint-*.json rows: the thirteen positives by rule and marker line (severity warning, CWE in the message), the near-miss negatives, the overlap with taint-html-output, the literal-only near rules silent on every BAD line, --rule narrowing, the three ids OFF by default and 0 when disabled.</summary>
/// <remarks>Same 66 checks as the runner (one test per Check line; the line numbers the runner prints in some check names are part of the check detail here, not of the test id). Fixture tests\fixtures\v167\rcg5\Taint167 is copied into the scratch folder and indexed there; every engine call is a SPAWNED engine (DLT.T3s1.Common, its rules\ equals the repo rules\). Category t4bs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v167_RCG5.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs6')]
  TDLT4bs6Rcg5Test = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1Rcg5Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4bs4.Common;

const
  Ids: array[0..2] of string = ('taint-format-string', 'taint-open-redirect', 'taint-regex-injection');
  Pos: array[0..12, 0..2] of string = (
    ('taint-format-string', 'fmt-direct-bad', 'CWE-134'), ('taint-format-string', 'fmt-createfmt-bad', 'CWE-134'),
    ('taint-format-string', 'fmt-helper-sink', 'CWE-134'), ('taint-format-string', 'fmt-fmtstr-bad', 'CWE-134'),
    ('taint-format-string', 'fmt-builder-bad', 'CWE-134'), ('taint-regex-injection', 'regex-ismatch-bad', 'CWE-1333'),
    ('taint-regex-injection', 'regex-create-bad', 'CWE-1333'), ('taint-regex-injection', 'regex-replace-static-bad', 'CWE-1333'),
    ('taint-regex-injection', 'regex-perl-bad', 'CWE-1333'), ('taint-open-redirect', 'redirect-send-bad', 'CWE-601'),
    ('taint-open-redirect', 'redirect-location-bad', 'CWE-601'), ('taint-open-redirect', 'redirect-indy-bad', 'CWE-601'),
    ('taint-open-redirect', 'redirect-indy-location-bad', 'CWE-601'));

function IsId(const pRule: string): Boolean;
begin
  Result:= (pRule = Ids[0]) or (pRule = Ids[1]) or (pRule = Ids[2]);
end;

function At(const pAll: TArray<TTwinFind>; const pRule: string; pLine: Integer): TArray<TTwinFind>;
begin
  Result:= nil;
  for var F: TTwinFind in pAll do
    if (F.Rule = pRule) and (F.Line = pLine) then
      Result:= Result + [F];
end;

function OnLine(const pAll: TArray<TTwinFind>; pLine: Integer): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in pAll do
    if F.Line = pLine then
      Inc(Result);
end;

procedure TDLT4bs6Rcg5Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs6rcg5');
  try
    TT4s.CopyTop(Fx, 'tests\fixtures\v167\rcg5\Taint167', 'fx');
    var Src: TArray<string>:= TFile.ReadAllLines(Fx.P('fx\uTaint167.pas'));
    var LineOf: TFunc<string, Integer>:=
      function(pMarker: string): Integer
      begin
        for var I: Integer:= 0 to High(Src) do
          if Src[I].Contains('{ ' + pMarker + ' }') then
            Exit(I + 1);
        raise EArgumentException.Create('marker not found: ' + pMarker);
      end;
    var Db: string:= Fx.P('fx.sqlite');
    TT3.Go(Fx, ['index', Fx.P('fx'), '--db', Db]);
    var Common: TArray<string>:= ['lint-all', '--db', Db, '--quiet'];
    var IdList: string:= string.Join(',', Ids);
    var All: TArray<TTwinFind>:= nil;
    for var F: TTwinFind in TT3.Finds(Fx, Common + ['--enable', IdList]) do
      if F.Rule.StartsWith('taint-') then
        All:= All + [F];
    var BadLines: TList<Integer>:= TList<Integer>.Create;
    try
      for var K: Integer:= 0 to High(Pos) do
      begin
        var Ln: Integer:= LineOf(Pos[K, 1]);
        BadLines.Add(Ln);
        var H: TArray<TTwinFind>:= At(All, Pos[K, 0], Ln);
        FRec.Add('positive ' + Pos[K, 1] + ' (' + Pos[K, 0] + ')', Length(H) = 1, 'line ' + IntToStr(Ln) + ' got ' + IntToStr(Length(H)));
        FRec.Add('severity warning ' + Pos[K, 1], (Length(H) = 1) and (H[0].Severity = 'warning'), 'got ' + (if Length(H) = 1 then H[0].Severity else '<none>'));
        FRec.Add('message names ' + Pos[K, 2] + ' ' + Pos[K, 1], (Length(H) = 1) and H[0].Msg.Contains(Pos[K, 2]), 'got ' + (if Length(H) = 1 then H[0].Msg else '<none>'));
      end;
      for var N: string in ['fmt-literal-good', 'fmt-paramstr-near', 'fmt-sanitized-near', 'fmt-append-near', 'regex-input-good', 'regex-escaped-near', 'regex-instance-replace-near', 'redirect-const-near', 'content-const-near'] do
        FRec.Add('negative ' + N, OnLine(All, LineOf(N)) = 0, 'a taint finding fired on line ' + IntToStr(LineOf(N)));
      var Html: Integer:= LineOf('content-tainted-html');
      FRec.Add('overlap: taint-html-output owns the tainted Content write', Length(At(All, 'taint-html-output', Html)) = 1);
      FRec.Add('overlap: taint-open-redirect silent on the Content write', Length(At(All, 'taint-open-redirect', Html)) = 0);
      for var M: string in ['redirect-send-bad', 'redirect-location-bad', 'redirect-indy-bad', 'redirect-indy-location-bad'] do
        FRec.Add('overlap: taint-html-output silent on ' + M, Length(At(All, 'taint-html-output', LineOf(M))) = 0);
      var NewN: Integer:= 0;
      for var F: TTwinFind in All do
        if IsId(F.Rule) and (F.Line <> LineOf('redirect-indy-param-gap')) and (F.Line <> LineOf('redirect-web-param-gap')) then
          Inc(NewN);
      FRec.Add('exactly the thirteen positives of the three ids', NewN = 13, 'got ' + IntToStr(NewN));  // dl:ok magic-literal@7e37 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number, count or literal copied from the runner check
      // step-0: the literal-only near rules stay silent on every BAD line
      var Near: TArray<string>:= ['format-argument-count', 'format-specifier-type-mismatch', 'format-string-not-formatted', 'sql-injection-format', 'invalid-regex-literal', 'regex-redos-literal', 'exception-text-in-response'];
      var Nf: TArray<TTwinFind>:= TT3.Finds(Fx, Common + ['--enable', string.Join(',', Near)]);
      var NearHits: Integer:= 0;
      for var F: TTwinFind in Nf do
        if BadLines.Contains(F.Line) then
          for var Nr: string in Near do
            if F.Rule = Nr then
              Inc(NearHits);
      FRec.Add('step-0: no near rule fires on a BAD line', NearHits = 0, 'got ' + IntToStr(NearHits));
      FRec.Add('step-0 positive control: format-argument-count fires on its literal line', Length(At(Nf, 'format-argument-count', LineOf('near-control-argcount'))) = 1);
      FRec.Add('near-control line: no taint finding', OnLine(All, LineOf('near-control-argcount')) = 0);
      var CtlN: Integer:= 0;
      for var F: TTwinFind in TT3.Finds(Fx, Common + ['--disable', IdList]) do
        if IsId(F.Rule) then
          Inc(CtlN);
      FRec.Add('positive control: the three ids disabled -> 0 findings', CtlN = 0, 'got ' + IntToStr(CtlN));
      var Rl: string:= TT3.Go(Fx, ['rules', '--json']).StdOut;
      if Rl.Contains('"taint-format-string"') then
      begin
        for var Id: string in Ids do
        begin
          FRec.Add('rule listed: ' + Id, Rl.Contains('"' + Id + '"'));
          var OneN: Integer:= 0;
          var OtherN: Integer:= 0;
          for var F: TTwinFind in TT3.Finds(Fx, Common + ['--rule', Id, '--enable', Id]) do
            if F.Rule.StartsWith('taint-') then
            begin
              Inc(OneN);
              if F.Rule <> Id then
                Inc(OtherN);
            end;
          FRec.Add('--rule ' + Id + ' narrows to ' + Id, (OneN > 0) and (OtherN = 0), 'got ' + IntToStr(OneN) + ' / other ' + IntToStr(OtherN));
        end;
        var DefN: Integer:= 0;
        for var F: TTwinFind in TT3.Finds(Fx, Common) do
          if IsId(F.Rule) then
            Inc(DefN);
        FRec.Add('default run: the three ids are OFF', DefN = 0, 'got ' + IntToStr(DefN));
      end;
    finally
      BadLines.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs6Rcg5Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs6Rcg5Test.T1Rcg5Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

// Rule-fixture positive control (run_rule_fixture_positive_control.ps1 OwnRunner map): this twin owns the fixtures of these rules since its PS runner run_v167_RCG5.ps1 was retired (1.71 POSCTLRETIRE).
// positive-control: taint-format-string
// positive-control: taint-open-redirect
// positive-control: taint-regex-injection

initialization
  TC4Registry.Add('T1Rcg5Check', [
    'positive fmt-direct-bad (taint-format-string)',
    'severity warning fmt-direct-bad',
    'message names CWE-134 fmt-direct-bad',
    'positive fmt-createfmt-bad (taint-format-string)',
    'severity warning fmt-createfmt-bad',
    'message names CWE-134 fmt-createfmt-bad',
    'positive fmt-helper-sink (taint-format-string)',
    'severity warning fmt-helper-sink',
    'message names CWE-134 fmt-helper-sink',
    'positive fmt-fmtstr-bad (taint-format-string)',
    'severity warning fmt-fmtstr-bad',
    'message names CWE-134 fmt-fmtstr-bad',
    'positive fmt-builder-bad (taint-format-string)',
    'severity warning fmt-builder-bad',
    'message names CWE-134 fmt-builder-bad',
    'positive regex-ismatch-bad (taint-regex-injection)',
    'severity warning regex-ismatch-bad',
    'message names CWE-1333 regex-ismatch-bad',
    'positive regex-create-bad (taint-regex-injection)',
    'severity warning regex-create-bad',
    'message names CWE-1333 regex-create-bad',
    'positive regex-replace-static-bad (taint-regex-injection)',
    'severity warning regex-replace-static-bad',
    'message names CWE-1333 regex-replace-static-bad',
    'positive regex-perl-bad (taint-regex-injection)',
    'severity warning regex-perl-bad',
    'message names CWE-1333 regex-perl-bad',
    'positive redirect-send-bad (taint-open-redirect)',
    'severity warning redirect-send-bad',
    'message names CWE-601 redirect-send-bad',
    'positive redirect-location-bad (taint-open-redirect)',
    'severity warning redirect-location-bad',
    'message names CWE-601 redirect-location-bad',
    'positive redirect-indy-bad (taint-open-redirect)',
    'severity warning redirect-indy-bad',
    'message names CWE-601 redirect-indy-bad',
    'positive redirect-indy-location-bad (taint-open-redirect)',
    'severity warning redirect-indy-location-bad',
    'message names CWE-601 redirect-indy-location-bad',
    'negative fmt-literal-good',
    'negative fmt-paramstr-near',
    'negative fmt-sanitized-near',
    'negative fmt-append-near',
    'negative regex-input-good',
    'negative regex-escaped-near',
    'negative regex-instance-replace-near',
    'negative redirect-const-near',
    'negative content-const-near',
    'overlap: taint-html-output owns the tainted Content write',
    'overlap: taint-open-redirect silent on the Content write',
    'overlap: taint-html-output silent on redirect-send-bad',
    'overlap: taint-html-output silent on redirect-location-bad',
    'overlap: taint-html-output silent on redirect-indy-bad',
    'overlap: taint-html-output silent on redirect-indy-location-bad',
    'exactly the thirteen positives of the three ids',
    'step-0: no near rule fires on a BAD line',
    'step-0 positive control: format-argument-count fires on its literal line',
    'near-control line: no taint finding',
    'positive control: the three ids disabled -> 0 findings',
    'rule listed: taint-format-string',
    '--rule taint-format-string narrows to taint-format-string',
    'rule listed: taint-open-redirect',
    '--rule taint-open-redirect narrows to taint-open-redirect',
    'rule listed: taint-regex-injection',
    '--rule taint-regex-injection narrows to taint-regex-injection',
    'default run: the three ids are OFF']);
  TDUnitX.RegisterTestFixture(TDLT4bs6Rcg5Test);

end.
