unit DLT.V270claims27b.LineDelete;

/// <summary>The automatic fixes that delete whole lines never take other code with them (2.7 CLAIMS27-B).</summary>
/// <remarks>Per rule one unit in tests\autofix\v270-linedel: the statement or declaration alone on its line, two on a line, a
/// single-line `if`, a `case` branch and a trailing comment, as far as the rule reports them. The unit is built with dcc and run,
/// fixed with `lint --fix --apply` (no compile gate: the bytes themselves are judged), compared with its .expected.pas, built and
/// run again. Until 2.6.0 self-assignment, unused-local and unused-private-member lost code here. Compiler checks pass as
/// skipped without rsvars.bat.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One test per rule whose fix deletes lines, and one for the reason given when a finding is left alone.</summary>
  [TestFixture]
  [Category('v270claims27b')]
  TLineDeleteTest = class
  public
    /// <summary>The fix writes the expected bytes, and the program prints what it printed before.</summary>
    /// <param name="pRule">Rule id = base name of the fixture.</param>
    [Test]
    [TestCase('self-assignment', 'self-assignment')]
    [TestCase('needless-exit', 'needless-exit')]
    [TestCase('outputdebugstring', 'outputdebugstring')]
    [TestCase('discarded-effect-free-result', 'discarded-effect-free-result')]
    [TestCase('inherited-without-ancestor', 'inherited-without-ancestor')]
    [TestCase('redundant-field-init', 'redundant-field-init')]
    [TestCase('superfluous-semicolon', 'superfluous-semicolon')]
    [TestCase('code-after-exit', 'code-after-exit')]
    [TestCase('redundant-continue-exit', 'redundant-continue-exit')]
    [TestCase('overwrite-before-read', 'overwrite-before-read')]
    [TestCase('write-only-local', 'write-only-local')]
    [TestCase('unused-local', 'unused-local')]
    [TestCase('unused-global', 'unused-global')]
    [TestCase('unused-private-member', 'unused-private-member')]
    [TestCase('trivial-accessor', 'trivial-accessor')]
    [TestCase('unneeded-forward-declaration', 'unneeded-forward-declaration')]
    [TestCase('consecutive-declaration-section', 'consecutive-declaration-section')]
    [TestCase('empty-declaration-section', 'empty-declaration-section')]
    [TestCase('legacy-initialization-section', 'legacy-initialization-section')]
    [TestCase('empty-finally', 'empty-finally')]
    [TestCase('duplicate-exception-handler', 'duplicate-exception-handler')]
    [TestCase('double-dictionary-lookup', 'double-dictionary-lookup')]
    [TestCase('case-same-branches', 'case-same-branches')]
    [TestCase('commented-out-code', 'commented-out-code')]
    procedure FixKeepsOtherCode(const pRule: string);
    /// <summary>A finding that stays is named with its line and the reason.</summary>
    [Test]
    procedure RefusalSaysWhy;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir,
  DLT.Fix.Common;

const
  FIXTURES = 'tests\autofix\v270-linedel\';
  RUN_TIMEOUT_MS = 60000;
  MAIN_DPR = 'program Main;'#13#10'{$APPTYPE CONSOLE}'#13#10'uses'#13#10'  Fixture in ''Fixture.pas'';'#13#10'begin'#13#10'  Run;'#13#10'end.'#13#10;

{ Copies the rule's unit to pWork as Fixture.pas beside a program that calls it. }
procedure Prepare(const pWork, pRule: string);
begin
  TFile.Copy(TDLPaths.Repo(FIXTURES + pRule + '.pas'), TPath.Combine(pWork, 'Fixture.pas'));
  TFile.WriteAllText(TPath.Combine(pWork, 'Main.dpr'), MAIN_DPR, TEncoding.ASCII);
end;

{ Builds and runs Main.dpr: its output, or the compiler errors after 'BUILD FAILED'. }
function OutputOf(const pWork: string): string;
begin
  var Exe: string:= TPath.Combine(pWork, 'Main.exe');
  if TFile.Exists(Exe) then TFile.Delete(Exe);
  var Detail: string;
  if not TFix.Compiles(pWork, 'Main.dpr', '-B -Q', Detail) then Exit('BUILD FAILED ' + Detail);
  if not TFile.Exists(Exe) then Exit('');   { no compiler here }
  Result:= TDLProcess.Run(Exe, [], pWork, RUN_TIMEOUT_MS).StdOut;
end;

{ Indexes pWork and applies the rule's fix. }
function ApplyFix(const pWork, pRule: string): string;
begin
  var Db: string:= TPath.Combine(pWork, 'i.sqlite');
  TDLEngine.Run(['index', pWork, '--db', Db, '--library-db', 'none'], pWork);
  Result:= TDLEngine.Run(['lint-all', '--db', Db, '--enable', pRule, '--fix', '--fix-rule', pRule, '--apply', '--no-backup',
    '--no-compile-gate'], pWork).Both;
end;

procedure TLineDeleteTest.FixKeepsOtherCode(const pRule: string);
begin
  var Work: string:= TDLWorkDir.New('v270linedel');
  try
    Prepare(Work, pRule);
    var Before: string:= OutputOf(Work);
    Assert.IsFalse(Before.StartsWith('BUILD FAILED'), 'the fixture itself: ' + Before);
    var Log: string:= ApplyFix(Work, pRule);
    Assert.AreEqual(TFile.ReadAllText(TDLPaths.Repo(FIXTURES + pRule + '.expected.pas')),
      TFile.ReadAllText(TPath.Combine(Work, 'Fixture.pas')), 'the written bytes; the engine said: ' + Log);
    Assert.AreEqual(Before, OutputOf(Work), 'the program after the fix');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TLineDeleteTest.RefusalSaysWhy;
begin
  var Work: string:= TDLWorkDir.New('v270linedel');
  try
    Prepare(Work, 'self-assignment');
    var Log: string:= ApplyFix(Work, 'self-assignment');
    Assert.Contains(Log, 'Fixture.pas:28 self-assignment not fixed: it is the one statement after `then`');
    Assert.Contains(Log, 'Fixture.pas:40 self-assignment not fixed: its line carries a dl:ok review');
    Assert.Contains(Log, 'Fixture.pas:43 self-assignment not fixed: it is the one statement after `:`');
    Assert.Contains(Log, 'Fixture.pas:53 self-assignment not fixed: it spans lines');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TLineDeleteTest);

end.
