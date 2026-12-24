unit DLT.T2a1.AllowDocCommentAnchor;

/// <summary>`allow --fix-line` aimed at a doc-drift finding's `///` line writes the marker on the declaration line,
/// leaves the doc comment byte-identical, suppresses the finding in lint-all and `lint --project-rules`, leaves an
/// unreviewed twin reporting, and still refuses a blank line.</summary>
/// <remarks>Twin of tests\autotest\run_allow_doc_comment_anchor.ps1 (14 checks -> 14 tests, same expectations;
/// every engine call --library-db none; stateful steps run in order inside one test sequence of the fixture).
/// Category t2a1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json;

type
  /// <summary>run_allow_doc_comment_anchor.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a1')]
  TDLT2a1AllowDocCommentAnchorTest = class
  strict private
    FWork: string;
    FSrc: string;
    FDb: string;
    FOrig: TArray<string>;
    FBeforeFs: TDLFindings;
    FAllowExit: Integer;
    FAfter: TArray<string>;
    FAfterFs: TDLFindings;
    FAfterRaw: string;
    FLintFs: TDLFindings;
    FLintRaw: string;
    FBlankExit: Integer;
    FSnapBefore: string;
    FSnapAfter: string;
    function LintAll: TDLFindings;
    function LintAllRaw: string;
  public
    /// <summary>Writes the fixture, indexes, lints, applies the allow, lints again, probes the blank line.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>SANITY lint-all reports doc-drift on Wrong at line 11.</summary>
    [Test] procedure SanityDriftOnWrong;
    /// <summary>SANITY lint-all reports doc-drift on Wrong2 at line 15.</summary>
    [Test] procedure SanityDriftOnWrong2;
    /// <summary>A allow on the /// line exits 0.</summary>
    [Test] procedure AllowExitsZero;
    /// <summary>B doc-comment line 11 byte-identical.</summary>
    [Test] procedure DocLine11Identical;
    /// <summary>B doc-comment line 12 byte-identical.</summary>
    [Test] procedure DocLine12Identical;
    /// <summary>B the marker is on the declaration line 13.</summary>
    [Test] procedure MarkerOnDeclarationLine;
    /// <summary>B nothing else changed (line count).</summary>
    [Test] procedure LineCountUnchanged;
    /// <summary>C lint-all: no doc-drift left on Wrong.</summary>
    [Test] procedure LintAllNoDriftOnWrong;
    /// <summary>C lint-all: the marker is neither unused nor stale.</summary>
    [Test] procedure MarkerNotUnusedNorStale;
    /// <summary>D POSITIVE CONTROL Wrong2 still reports doc-drift.</summary>
    [Test] procedure ControlWrong2StillReports;
    /// <summary>E lint file --project-rules: no doc-drift on Wrong.</summary>
    [Test] procedure ProjectRulesNoDriftOnWrong;
    /// <summary>E lint file --project-rules: Wrong2 still reports.</summary>
    [Test] procedure ProjectRulesWrong2Reports;
    /// <summary>F CONTROL a blank line is still refused (exit 1).</summary>
    [Test] procedure BlankLineRefused;
    /// <summary>F ... and the file is untouched.</summary>
    [Test] procedure BlankLineFileUntouched;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.WorkDir,
  DLT.T2a1;

function TDLT2a1AllowDocCommentAnchorTest.LintAllRaw: string;
begin
  Result:= TDLEngine.Run(['lint-all', '--db', FDb, '--json', '--library-db', 'none'], FWork).StdOut;
end;

function TDLT2a1AllowDocCommentAnchorTest.LintAll: TDLFindings;
begin
  var Raw: string:= LintAllRaw;
  var B: Integer:= Raw.IndexOf('[');
  Result:= (if B < 0 then Default(TDLFindings) else TDLJson.Findings(Raw.Substring(B)));
end;

procedure TDLT2a1AllowDocCommentAnchorTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2a1allowdoc');
  FSrc:= TPath.Combine(FWork, 'allowdoc.pas');
  FDb:= TPath.Combine(FWork, 'allowdoc.sqlite');
  TT2a1.PutLines(FSrc, ['unit allowdoc;', '', 'interface', '', 'uses', '  System.SysUtils;', '', 'type', '  ENever = class(Exception);', '',
    '/// <summary>Documents a class nothing raises.</summary>',
    '/// <exception cref="ENever">Never raised.</exception>',
    'procedure Wrong;',
    '',
    '/// <summary>Same shape, not reviewed: the positive control.</summary>',
    '/// <exception cref="ENever">Never raised.</exception>',
    'procedure Wrong2;',
    '', 'implementation', '',
    'procedure Wrong;', 'begin', '  Sleep(1);', 'end;', '',
    'procedure Wrong2;', 'begin', '  Sleep(2);', 'end;', '', 'end.']);
  FOrig:= TT2a1.GetLines(FSrc);
  TDLEngine.Run(['index', FWork, '--db', FDb, '--library-db', 'none'], FWork);
  FBeforeFs:= LintAll;
  FAllowExit:= TDLEngine.Run(['allow', FSrc, '--fix-line', '11', '--fix-rule', 'doc-drift', '--apply', '--db', FDb, '--library-db', 'none'], FWork).ExitCode;
  FAfter:= TT2a1.GetLines(FSrc);
  FAfterRaw:= LintAllRaw;
  FAfterFs:= LintAll;
  var Lo: string:= TDLEngine.Run(['lint', FSrc, '--db', FDb, '--project-rules', '--format', 'json', '--library-db', 'none'], FWork).StdOut;
  FLintRaw:= Lo;
  var B: Integer:= Lo.IndexOf('[');
  FLintFs:= (if B < 0 then Default(TDLFindings) else TDLJson.Findings(Lo.Substring(B)));
  FSnapBefore:= TT2a1.Get(FSrc);
  FBlankExit:= TDLEngine.Run(['allow', FSrc, '--fix-line', '14', '--fix-rule', 'doc-drift', '--apply', '--db', FDb, '--library-db', 'none'], FWork).ExitCode;
  FSnapAfter:= TT2a1.Get(FSrc);
end;

procedure TDLT2a1AllowDocCommentAnchorTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a1AllowDocCommentAnchorTest.SanityDriftOnWrong;
begin
  Assert.IsTrue(FBeforeFs.Has('doc-drift', 11), 'SANITY: lint-all reports doc-drift on Wrong at its /// line 11; ' + FBeforeFs.Summary);
end;

procedure TDLT2a1AllowDocCommentAnchorTest.SanityDriftOnWrong2;
begin
  Assert.IsTrue(FBeforeFs.Has('doc-drift', 15), 'SANITY: lint-all reports doc-drift on Wrong2 at its /// line 15; ' + FBeforeFs.Summary);
end;

procedure TDLT2a1AllowDocCommentAnchorTest.AllowExitsZero;
begin
  Assert.AreEqual(0, FAllowExit, 'A: allow on the /// line exits 0');
end;

procedure TDLT2a1AllowDocCommentAnchorTest.DocLine11Identical;
begin
  Assert.AreEqual(FOrig[10], FAfter[10], 'B: doc-comment line 11 byte-identical');
end;

procedure TDLT2a1AllowDocCommentAnchorTest.DocLine12Identical;
begin
  Assert.AreEqual(FOrig[11], FAfter[11], 'B: doc-comment line 12 byte-identical');
end;

procedure TDLT2a1AllowDocCommentAnchorTest.MarkerOnDeclarationLine;
begin
  Assert.IsTrue(TRegEx.IsMatch(FAfter[12], '^procedure Wrong;\s+// dl:ok doc-drift@[0-9a-f]{4}'), 'B: the marker is on the declaration line 13: ' + FAfter[12]);
end;

procedure TDLT2a1AllowDocCommentAnchorTest.LineCountUnchanged;
begin
  Assert.AreEqual<Integer>(Length(FOrig), Length(FAfter), 'B: nothing else changed (line count)');
end;

procedure TDLT2a1AllowDocCommentAnchorTest.LintAllNoDriftOnWrong;
begin
  Assert.IsTrue(FAfterFs.Has('doc-drift', 15), 'control: Wrong2 still reports doc-drift in the same run, so the silence below is real');
  Assert.IsFalse(FAfterFs.Has('doc-drift', 11), 'C: lint-all: no doc-drift left on Wrong; ' + FAfterRaw);
end;

procedure TDLT2a1AllowDocCommentAnchorTest.MarkerNotUnusedNorStale;
begin
  var N: Integer:= 0;
  for var F: TDLFinding in FAfterFs.Items do
    if F.Rule.StartsWith('review-marker-') then
      Inc(N);
  Assert.IsTrue(FAfterFs.Has('doc-drift', 15), 'control: the run reports findings (Wrong2 doc-drift), so 0 marker findings is not an empty run');
  Assert.AreEqual(0, N, 'C: lint-all: the marker is neither unused nor stale; ' + FAfterFs.Summary);
end;

procedure TDLT2a1AllowDocCommentAnchorTest.ControlWrong2StillReports;
begin
  Assert.IsTrue(FAfterFs.Has('doc-drift', 15), 'D: POSITIVE CONTROL Wrong2 still reports doc-drift at line 15; ' + FAfterFs.Summary);
end;

procedure TDLT2a1AllowDocCommentAnchorTest.ProjectRulesNoDriftOnWrong;
begin
  Assert.IsTrue(FLintFs.Has('doc-drift', 15), 'control: Wrong2 still reports doc-drift in the same run, so the silence below is real');
  Assert.IsFalse(FLintFs.Has('doc-drift', 11), 'E: lint <file> --project-rules: no doc-drift on Wrong; ' + FLintRaw);
end;

procedure TDLT2a1AllowDocCommentAnchorTest.ProjectRulesWrong2Reports;
begin
  Assert.IsTrue(FLintFs.Has('doc-drift', 15), 'E: lint <file> --project-rules: Wrong2 still reports; ' + FLintRaw);
end;

procedure TDLT2a1AllowDocCommentAnchorTest.BlankLineRefused;
begin
  Assert.AreEqual(1, FBlankExit, 'F: CONTROL a blank line is still refused (exit 1)');
end;

procedure TDLT2a1AllowDocCommentAnchorTest.BlankLineFileUntouched;
begin
  Assert.AreEqual(FSnapBefore, FSnapAfter, 'F: ... and the file is untouched');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a1AllowDocCommentAnchorTest);

end.
