unit DLT.T4fS10.LintVerbReportsUnusedMarker;

/// <summary>Twin of run_lint_verb_reports_unused_marker.ps1: the `lint` verb must report review-marker-unused and review-marker-malformed (DoLint used to pass nil as the scanned set). Fixture: App.dpr + uMember.pas (a project member with a DEAD, a MALFORMED and a LIVE marker) + uLoose.pas (not a member, a dead marker of its own that must never be reported through the directory form).</summary>
/// <remarks>Twin of run_lint_verb_reports_unused_marker.ps1. 8 checks, 1:1 with the runner (two PRECONDITIONs on lint-all, lint file x2, two CONTROLs, lint dir x2). Every engine call is a spawned process on a scratch fixture and its own scratch index (_D-RAG\App.sqlite). Category t4fS10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_verb_reports_unused_marker.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fS10')]
  TDLT4fS10LintVerbReportsUnusedMarkerTest = class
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
    procedure T1S10LintVerbMarkerCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  IdPre1 = 'PRECONDITION: lint-all sees an unused marker in the member';
  IdPre2 = 'PRECONDITION: lint-all sees a malformed marker in the member';
  IdFileUnused = 'lint <file> reports review-marker-unused';
  IdFileMalformed = 'lint <file> reports review-marker-malformed';
  IdLive = 'CONTROL: the LIVE marker is not reported unused';
  IdSuppressed = 'CONTROL: and the finding it covers stays suppressed';
  IdDirMember = 'lint <dir> reports the MEMBER''s unused marker';
  IdDirLoose = 'CONTROL: lint <dir> does NOT report the NON-MEMBER''s marker';
  TextMember =
    'unit uMember;'#10#10'interface'#10#10'procedure Go(const AItems: array of string; out AOut: string);'#10#10'implementation'#10#10'uses'#10'  System.SysUtils;'#10#10 +
    'procedure Go(const AItems: array of string; out AOut: string);'#10'var'#10'  I  : Integer;'#10'  Str: string ;'#10'begin'#10 +
    '  Str := ''''; // dl:ok bare-except@dead'#10'  for I := Low(AItems) to High(AItems) do'#10 +
    '    Str := Str + Format('' [%d] %s'', [I, AItems[I]]); // dl:ok concat-in-loop'#10 +
    '  AOut := Str + IntToStr(31337); // dl:ok not-a-real-rule-id'#10'end;'#10#10'end.';
  TextApp = 'program App;'#10'uses'#10'  uMember in ''uMember.pas'';'#10'begin'#10'end.';
  TextLoose = 'unit uLoose;'#10#10'interface'#10#10'procedure Loose;'#10#10'implementation'#10#10'procedure Loose;'#10'begin'#10'  // dl:ok bare-except@alsodead'#10'end;'#10#10'end.';

{ The lines of pText whose finding is of pRule, as the runner's RuleLines: ':<line>:<col> [sev] <rule>:'. }
function RuleLines(const pText, pRule: string): TArray<Integer>;
begin
  var Acc: TList<Integer>:= TList<Integer>.Create;
  try
    for var L: string in pText.Replace(#13#10, #10).Split([#10]) do
    begin
      var M: TMatch:= TRegEx.Match(L, ':(\d+):\d+\s+\[\w+\]\s+' + TRegEx.Escape(pRule) + ':', [roIgnoreCase]);
      if M.Success then
      begin
        var N: Integer:= StrToInt(M.Groups[1].Value);
        if not Acc.Contains(N) then Acc.Add(N);
      end;
    end;
    Acc.Sort;
    Result:= Acc.ToArray;
  finally
    Acc.Free;
  end;
end;

function HasLine(const pList: TArray<Integer>; pLine: Integer): Boolean;
begin
  for var L: Integer in pList do
    if L = pLine then Exit(True);
  Result:= False;
end;

procedure TDLT4fS10LintVerbReportsUnusedMarkerTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fS10-unusedmarker');
  try
    var Eng: string:= TT3.Exe;
    var Work: string:= Fx.Work;
    TDirectory.CreateDirectory(Fx.P('_D-RAG'));
    Fx.Put('uMember.pas', TextMember);
    Fx.Put('App.dpr', TextApp);
    Fx.Put('uLoose.pas', TextLoose);
    var Db: string:= TT4fDb.Guard(Fx.P('_D-RAG\App.sqlite'));
    TDLProcess.Run(Eng, ['index', '--project', Fx.P('App.dpr'), '--db', Db], Work);
    var Member: string:= Fx.P('uMember.pas');

    var AllOut: string:= TDLProcess.Run(Eng, ['lint-all', '--db', Db], Work).Both;
    var AllUnused: TArray<Integer>:= RuleLines(AllOut, 'review-marker-unused');
    var AllMalformed: TArray<Integer>:= RuleLines(AllOut, 'review-marker-malformed');
    FRec.Add(IdPre1, Length(AllUnused) >= 1, 'lint-all found none -- the fixture does not contain the case under test');
    FRec.Add(IdPre2, Length(AllMalformed) >= 1, 'lint-all found none -- the fixture does not contain the case under test');

    var FileOut: string:= TDLProcess.Run(Eng, ['lint', Member, '--db', Db], Work).Both;
    var FileUnused: TArray<Integer>:= RuleLines(FileOut, 'review-marker-unused');
    var FileMalformed: TArray<Integer>:= RuleLines(FileOut, 'review-marker-malformed');
    FRec.Add(IdFileUnused, Length(FileUnused) >= 1, 'DoLint passes nil for AScannedFiles, so the rule cannot fire at all');
    FRec.Add(IdFileMalformed, Length(FileMalformed) >= 1, 'same cause -- the scan that finds malformed markers never runs');

    var ConcatLine: Integer:= 0;
    var Src: TArray<string>:= TFile.ReadAllText(Member).Replace(#13#10, #10).Split([#10]);
    for var I: Integer:= 0 to High(Src) do
      if TRegEx.IsMatch(Src[I], 'dl:ok concat-in-loop\s*$') then ConcatLine:= I + 1;
    FRec.Add(IdLive, (ConcatLine > 0) and not HasLine(FileUnused, ConcatLine), 'line ' + IntToStr(ConcatLine) + ' was reported -- a working marker is being called dead');
    FRec.Add(IdSuppressed, Length(RuleLines(FileOut, 'concat-in-loop')) = 0, 'the marker stopped suppressing -- the scanned set must not change suppression');

    var DirOut: string:= TDLProcess.Run(Eng, ['lint', Work, '--db', Db], Work).Both;
    FRec.Add(IdDirMember, Length(RuleLines(DirOut, 'review-marker-unused')) >= 1);
    var DirLoose: Boolean:= False;
    for var L: string in DirOut.Replace(#13#10, #10).Split([#10]) do
      if TRegEx.IsMatch(L, 'uLoose\.pas.*review-marker', [roIgnoreCase]) then DirLoose:= True;
    FRec.Add(IdDirLoose, not DirLoose, 'the raw walk was used as the scanned set -- markers are now reported in files the run drops');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fS10LintVerbReportsUnusedMarkerTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fS10LintVerbReportsUnusedMarkerTest.T1S10LintVerbMarkerCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S10LintVerbMarkerCheck', [IdPre1, IdPre2, IdFileUnused, IdFileMalformed, IdLive, IdSuppressed, IdDirMember, IdDirLoose]);
  TDUnitX.RegisterTestFixture(TDLT4fS10LintVerbReportsUnusedMarkerTest);

end.
