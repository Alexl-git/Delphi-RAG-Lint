unit DLT.T2a1.AllowSupersedesMarker;

/// <summary>`allow` on a wrapped statement whose reviewed marker sits on a continuation line supersedes that marker
/// instead of leaving a second, unused one; a same-rule marker on another statement is untouched; an unrelated
/// dead marker stays reported.</summary>
/// <remarks>Twin of tests\autotest\run_allow_supersedes_marker.ps1 (11 checks -> 11 tests, same expectations; the
/// project is a .dpr indexed with `index --project`, linted with lint-all). Category t2a1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json;

type
  /// <summary>run_allow_supersedes_marker.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a1')]
  TDLT2a1AllowSupersedesMarkerTest = class
  strict private
    FWork: string;
    FDb: string;
    FIndexExit: Integer;
    FOrig: TArray<string>;
    FPost: TArray<string>;
    FAnchor, FWrapEnd, FOtherLn, FQuietLn: Integer;
    FBefore: TArray<TDLFinding>;
    FAfter: TArray<TDLFinding>;
    FAllowExit: Integer;
    function Report: TArray<TDLFinding>;
    function HasRule(const pFs: TArray<TDLFinding>; const pRule: string; pLine: Integer): Boolean;
  public
    /// <summary>Writes the project, indexes, lints, allows, reindexes and lints again.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>fixture indexed.</summary>
    [Test] procedure FixtureIndexed;
    /// <summary>fixture lines located.</summary>
    [Test] procedure FixtureLinesLocated;
    /// <summary>precondition: the anchor is a WRAPPED statement.</summary>
    [Test] procedure PreconditionWrappedStatement;
    /// <summary>precondition: the wrapped statement reports concat-in-loop before allow.</summary>
    [Test] procedure PreconditionReportsBeforeAllow;
    /// <summary>allow --apply exits 0.</summary>
    [Test] procedure AllowApplyExitsZero;
    /// <summary>1 the wrapped statement's concat-in-loop is suppressed.</summary>
    [Test] procedure WrappedStatementSuppressed;
    /// <summary>2 no review-marker-unused on the reviewed statement.</summary>
    [Test] procedure NoUnusedOnReviewedStatement;
    /// <summary>3 exactly one dl:ok concat-in-loop on the reviewed statement.</summary>
    [Test] procedure ExactlyOneMarkerOnStatement;
    /// <summary>4 CONTROL the same rule's marker on another statement is byte-identical.</summary>
    [Test] procedure ControlOtherStatementIdentical;
    /// <summary>4b CONTROL that statement still reports concat-in-loop.</summary>
    [Test] procedure ControlOtherStatementStillReports;
    /// <summary>5 CONTROL the unrelated dead marker is still reported.</summary>
    [Test] procedure ControlDeadMarkerStillReported;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.WorkDir,
  DLT.T2a1;

const
  UNIT_RT = '''
unit uRt;
interface
procedure Build(const AItems: array of string; out AOut: string);
procedure Other(const AItems: array of string; out AOut: string);
procedure Quiet(out AOut: string);
implementation
uses
  System.SysUtils;
procedure Build(const AItems: array of string; out AOut: string);
var
  I  : Integer;
  Str: string ;
begin
  Str := '';
  for I := Low(AItems) to High(AItems) do
    Str := Str + Format(
      ' [%d] item: %s', [I, AItems[I]]); // @OK@ concat-in-loop@54b7
  AOut := Str;
end;
// CONTROL (case 4): the SAME rule, a DIFFERENT statement. An allow aimed at
// Build's statement must not touch this one -- span-scoped, not file-scoped.
procedure Other(const AItems: array of string; out AOut: string);
var
  I  : Integer;
  Str: string ;
begin
  Str := '';
  for I := Low(AItems) to High(AItems) do
    Str := Str + AItems[I]; // @OK@ concat-in-loop@dead
  AOut := Str;
end;
// CONTROL (case 5): a dead marker for an UNRELATED rule. concat-in-loop never
// fires here, so this marker is genuinely unused and must STAY reported. If the
// fix had worked by quieting review-marker-unused, this goes silent.
procedure Quiet(out AOut: string);
begin
  AOut := 'x'; // @OK@ concat-in-loop@beef
end;
end.
''';

  DPR_APP = '''
program App;
uses
  uRt in 'uRt.pas';
begin
end.
''';

function TDLT2a1AllowSupersedesMarkerTest.Report: TArray<TDLFinding>;
begin
  var Raw: string:= TDLEngine.Run(['lint-all', '--db', FDb, '--json'], FWork).StdOut;
  var B: Integer:= Raw.IndexOf('[');
  Result:= (if B < 0 then nil else TDLJson.Findings(Raw.Substring(B)).Items);
end;

function TDLT2a1AllowSupersedesMarkerTest.HasRule(const pFs: TArray<TDLFinding>; const pRule: string; pLine: Integer): Boolean;
begin
  Result:= False;
  for var F: TDLFinding in pFs do
    if (F.Rule = pRule) and (F.StartLine = pLine) then
      Exit(True);
end;

procedure TDLT2a1AllowSupersedesMarkerTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2a1supersede');
  TDirectory.CreateDirectory(TPath.Combine(FWork, '_D-RAG'));
  var Pas: string:= TPath.Combine(FWork, 'uRt.pas');
  var Dpr: string:= TPath.Combine(FWork, 'App.dpr');
  TT2a1.Put(Pas, UNIT_RT.Replace('@OK@', 'dl:ok'));
  TT2a1.Put(Dpr, DPR_APP);
  FDb:= TPath.Combine(FWork, '_D-RAG\App.sqlite');
  FIndexExit:= TDLEngine.Run(['index', '--project', Dpr, '--db', FDb], FWork).ExitCode;
  FOrig:= TT2a1.GetLines(Pas);
  FAnchor:= TT2a1.LineOf(FOrig, 'Str := Str + Format(');
  FWrapEnd:= TT2a1.LineOf(FOrig, ' [%d] item: %s''');
  FOtherLn:= TT2a1.LineOf(FOrig, 'Str := Str + AItems[I];');
  FQuietLn:= TT2a1.LineOf(FOrig, 'AOut := ''x'';');
  FBefore:= Report;
  FAllowExit:= TDLEngine.Run(['allow', Pas, '--fix-line', IntToStr(FAnchor), '--fix-rule', 'concat-in-loop', '--apply'], FWork).ExitCode;
  TDLEngine.Run(['index', '--project', Dpr, '--db', FDb], FWork);
  FAfter:= Report;
  FPost:= TT2a1.GetLines(Pas);
end;

procedure TDLT2a1AllowSupersedesMarkerTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a1AllowSupersedesMarkerTest.FixtureIndexed;
begin
  Assert.IsTrue(TFile.Exists(FDb) and (FIndexExit = 0), 'fixture indexed; exit=' + IntToStr(FIndexExit));
end;

procedure TDLT2a1AllowSupersedesMarkerTest.FixtureLinesLocated;
begin
  Assert.IsTrue((FAnchor > 0) and (FWrapEnd > 0) and (FOtherLn > 0) and (FQuietLn > 0),
    Format('fixture lines located: anchor=%d wrapEnd=%d other=%d quiet=%d', [FAnchor, FWrapEnd, FOtherLn, FQuietLn]));
end;

procedure TDLT2a1AllowSupersedesMarkerTest.PreconditionWrappedStatement;
begin
  Assert.IsFalse(TRegEx.IsMatch(FOrig[FAnchor - 1], ';\s*$'), 'the anchor must be a WRAPPED statement (no ";"): ' + FOrig[FAnchor - 1]);
end;

procedure TDLT2a1AllowSupersedesMarkerTest.PreconditionReportsBeforeAllow;
begin
  Assert.IsTrue(HasRule(FBefore, 'concat-in-loop', FAnchor), 'the wrapped statement reports concat-in-loop before allow');
end;

procedure TDLT2a1AllowSupersedesMarkerTest.AllowApplyExitsZero;
begin
  Assert.AreEqual(0, FAllowExit, 'allow --apply exits 0');
end;

procedure TDLT2a1AllowSupersedesMarkerTest.WrappedStatementSuppressed;
begin
  Assert.IsTrue(HasRule(FBefore, 'concat-in-loop', FAnchor), 'control: before the allow the wrapped statement reports concat-in-loop, so the silence below is real');
  Assert.IsFalse(HasRule(FAfter, 'concat-in-loop', FAnchor), '1. the wrapped statement''s concat-in-loop is SUPPRESSED (line ' + IntToStr(FAnchor) + ')');
end;

procedure TDLT2a1AllowSupersedesMarkerTest.NoUnusedOnReviewedStatement;
begin
  var Bad: string:= '';
  for var F: TDLFinding in FAfter do
    if (F.Rule = 'review-marker-unused') and (F.StartLine >= FAnchor) and (F.StartLine <= FWrapEnd) then
      Bad:= Bad + IntToStr(F.StartLine) + ' ';
  Assert.AreEqual('', Bad, '2. no review-marker-unused on the reviewed statement (lines ' + IntToStr(FAnchor) + '-' + IntToStr(FWrapEnd) + ')');
end;

procedure TDLT2a1AllowSupersedesMarkerTest.ExactlyOneMarkerOnStatement;
begin
  var N: Integer:= 0;
  for var I: Integer:= FAnchor - 1 to FWrapEnd - 1 do
    if TRegEx.IsMatch(FPost[I], 'dl:ok[^/]*concat-in-loop') then
      Inc(N);
  Assert.AreEqual(1, N, '3. exactly ONE dl:ok concat-in-loop on the reviewed statement');
end;

procedure TDLT2a1AllowSupersedesMarkerTest.ControlOtherStatementIdentical;
begin
  Assert.AreEqual(FOrig[FOtherLn - 1], FPost[FOtherLn - 1], '4. CONTROL: the same rule''s marker on a DIFFERENT statement is byte-identical (line ' + IntToStr(FOtherLn) + ')');
end;

procedure TDLT2a1AllowSupersedesMarkerTest.ControlOtherStatementStillReports;
begin
  Assert.IsTrue(HasRule(FAfter, 'concat-in-loop', FOtherLn), '4b. CONTROL: and that statement still reports concat-in-loop');
end;

procedure TDLT2a1AllowSupersedesMarkerTest.ControlDeadMarkerStillReported;
begin
  var N: Integer:= 0;
  for var F: TDLFinding in FAfter do
    if (F.StartLine = FQuietLn) and F.Rule.StartsWith('review-marker-') then
      Inc(N);
  Assert.IsTrue(N >= 1, '5. CONTROL: the unrelated dead marker is STILL reported stale-or-unused (line ' + IntToStr(FQuietLn) + ')');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a1AllowSupersedesMarkerTest);

end.
