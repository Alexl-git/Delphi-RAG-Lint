unit DLT.Fix.AppliedAccounting;

/// <summary>`lint --fix --json` reports applied=true only for a finding whose fix wrote an edit: preview rows,
/// applied rows, a non-fixable row and fixes whose edits are all away from the finding's line.</summary>
/// <remarks>Twin of tests\autofix\run_fix_applied_accounting.ps1 (14 fixed checks + 6 per-rule cases -> 20 tests, same
/// expectations; the old runner skipped the flag checks silently when the row was absent, the twin fails them).
/// Category fix.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Fix.Common;

type
  /// <summary>run_fix_applied_accounting.ps1 twin.</summary>
  [TestFixture]
  [Category('fix')]
  TDLFixAppliedAccountingTest = class
  strict private
    FWork: string;
    FPreview: TFixRows;
    FApply: TFixRows;
    FNoEdit: TFixRows;
    FOffLine: TFixRows;
    FDtorBefore: string;
    FDtorAfter: string;
    function RowOf(const pRows: TFixRows; const pRule: string): TFixRow;
  public
    /// <summary>Runs the preview, apply, no-edit and off-line scenarios once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>preview: finding present.</summary>
    [Test] procedure PreviewFindingPresent;
    /// <summary>preview: fixable=true.</summary>
    [Test] procedure PreviewFixable;
    /// <summary>preview: applied=false.</summary>
    [Test] procedure PreviewNotApplied;
    /// <summary>preview: preview=true.</summary>
    [Test] procedure PreviewFlag;
    /// <summary>apply: applied=true.</summary>
    [Test] procedure ApplyApplied;
    /// <summary>apply: preview=false.</summary>
    [Test] procedure ApplyNotPreview;
    /// <summary>no-edit: non-fixable finding present.</summary>
    [Test] procedure NoEditFindingPresent;
    /// <summary>no-edit: fixable=false.</summary>
    [Test] procedure NoEditNotFixable;
    /// <summary>no-edit: applied=false (no edit).</summary>
    [Test] procedure NoEditNotApplied;
    /// <summary>off-line: fixture has no System.SysUtils.</summary>
    [Test] procedure OffLineFixtureHasNoSysUtils;
    /// <summary>off-line: finding present.</summary>
    [Test] procedure OffLineFindingPresent;
    /// <summary>off-line: FreeAndNil inserted.</summary>
    [Test] procedure OffLineFreeAndNilInserted;
    /// <summary>off-line: System.SysUtils added.</summary>
    [Test] procedure OffLineSysUtilsAdded;
    /// <summary>off-line: applied=true.</summary>
    [Test] procedure OffLineApplied;
    /// <summary>A fix editing above the finding's line reports applied=true and changes the file.</summary>
    /// <param name="pRule">Rule id; the first non-.fixed fixture of the rule's folder is used.</param>
    [Test]
    [TestCase('create-inside-try', 'create-inside-try')]
    [TestCase('field-by-name-in-loop', 'field-by-name-in-loop')]
    [TestCase('swap-without-temp', 'swap-without-temp')]
    [TestCase('unprotected-object-free', 'unprotected-object-free')]
    [TestCase('doc-orphan-block', 'doc-orphan-block')]
    [TestCase('begin-end-pair-not-in-finally', 'begin-end-pair-not-in-finally')]
    procedure OffLineRuleApplied(const pRule: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  DLT.Engine,
  DLT.WorkDir,
  DLT.FX;

const
  FIX_DIR = 'tests\autofix\fixtures\';
  RULE_NN = 'redundant-not-not';

function TDLFixAppliedAccountingTest.RowOf(const pRows: TFixRows; const pRule: string): TFixRow;
begin
  pRows.First(pRule, Result);
end;

procedure TDLFixAppliedAccountingTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('fixapplied');
  var Nn: string:= TDLWorkDir.CopyInto(TFX.Fixture(FIX_DIR + 'redundant_not_not.pas'), FWork);
  FPreview:= TFix.Rows(TDLEngine.Run(['lint', '--file', Nn, '--fix', '--fix-line', '12', '--fix-rule', RULE_NN, '--json'],
    FWork).StdOut);
  TDLWorkDir.CopyInto(TFX.Fixture(FIX_DIR + 'redundant_not_not.pas'), FWork);
  FApply:= TFix.Rows(TDLEngine.Run(['lint', '--file', Nn, '--fix', '--fix-line', '12', '--fix-rule', RULE_NN, '--json',
    '--apply', '--no-compile-gate'], FWork).StdOut);
  var Gating: string:= TDLWorkDir.CopyInto(TFX.Fixture(FIX_DIR + 'gating\gating.pas'), FWork);
  FNoEdit:= TFix.Rows(TDLEngine.Run(['lint', '--file', Gating, '--fix', '--fix-line', '12', '--json', '--apply', '--no-compile-gate'],
    FWork).StdOut);
  var Dtor: string:= TPath.Combine(FWork, 'dtor.pas');
  FDtorBefore:= TFile.ReadAllText(TFX.Fixture(FIX_DIR + 'field-created-not-freed\dtor.pas')).Replace(
    'implementation'#13#10#13#10'uses'#13#10'  System.SysUtils;'#13#10, 'implementation'#13#10);
  TDLWorkDir.WriteAsciiCrlf(Dtor, FDtorBefore);
  FOffLine:= TFix.Rows(TDLEngine.Run(['lint', '--file', Dtor, '--fix', '--fix-rule', 'field-created-not-freed', '--json',
    '--apply', '--no-compile-gate', '--no-backup'], FWork).StdOut);
  FDtorAfter:= TFile.ReadAllText(Dtor);
end;

procedure TDLFixAppliedAccountingTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLFixAppliedAccountingTest.PreviewFindingPresent;
begin
  Assert.IsTrue(FPreview.CountOf(RULE_NN) > 0, 'finding present: ' + FPreview.Summary);
end;

procedure TDLFixAppliedAccountingTest.PreviewFixable;
begin
  Assert.IsTrue(RowOf(FPreview, RULE_NN).Fixable = ftTrue, 'fixable=true');
end;

procedure TDLFixAppliedAccountingTest.PreviewNotApplied;
begin
  Assert.IsTrue(RowOf(FPreview, RULE_NN).Applied = ftFalse, 'applied=false');
end;

procedure TDLFixAppliedAccountingTest.PreviewFlag;
begin
  Assert.IsTrue(RowOf(FPreview, RULE_NN).Preview = ftTrue, 'preview=true');
end;

procedure TDLFixAppliedAccountingTest.ApplyApplied;
begin
  Assert.IsTrue(RowOf(FApply, RULE_NN).Applied = ftTrue, 'applied=true: ' + FApply.Summary);
end;

procedure TDLFixAppliedAccountingTest.ApplyNotPreview;
begin
  Assert.IsTrue(RowOf(FApply, RULE_NN).Preview = ftFalse, 'preview=false: ' + FApply.Summary);
end;

procedure TDLFixAppliedAccountingTest.NoEditFindingPresent;
begin
  Assert.IsTrue(FNoEdit.CountOf('used-before-assignment') > 0, 'non-fixable finding present: ' + FNoEdit.Summary);
end;

procedure TDLFixAppliedAccountingTest.NoEditNotFixable;
begin
  Assert.IsTrue(RowOf(FNoEdit, 'used-before-assignment').Fixable = ftFalse, 'fixable=false');
end;

procedure TDLFixAppliedAccountingTest.NoEditNotApplied;
begin
  Assert.IsTrue(RowOf(FNoEdit, 'used-before-assignment').Applied = ftFalse, 'applied=false (no edit)');
end;

procedure TDLFixAppliedAccountingTest.OffLineFixtureHasNoSysUtils;
begin
  Assert.IsFalse(FDtorBefore.Contains('System.SysUtils'), 'fixture has no System.SysUtils');
end;

procedure TDLFixAppliedAccountingTest.OffLineFindingPresent;
begin
  Assert.IsTrue(FOffLine.CountOf('field-created-not-freed') > 0, 'finding present: ' + FOffLine.Summary);
end;

procedure TDLFixAppliedAccountingTest.OffLineFreeAndNilInserted;
begin
  Assert.IsTrue(FDtorAfter.Contains('FreeAndNil(FX);'), 'FreeAndNil inserted');
end;

procedure TDLFixAppliedAccountingTest.OffLineSysUtilsAdded;
begin
  Assert.IsTrue(FDtorAfter.Contains('System.SysUtils'), 'System.SysUtils added');
end;

procedure TDLFixAppliedAccountingTest.OffLineApplied;
begin
  Assert.IsTrue(RowOf(FOffLine, 'field-created-not-freed').Applied = ftTrue, 'applied=true');
end;

procedure TDLFixAppliedAccountingTest.OffLineRuleApplied(const pRule: string);
begin
  var Names: TList<string>:= TList<string>.Create;
  try
    for var F: string in TDirectory.GetFiles(TFX.Fixture(FIX_DIR + pRule), '*.pas') do
      if not TPath.GetFileName(F).EndsWith('.fixed.pas') then
        Names.Add(F);
    Names.Sort(TComparer<string>.Construct(
      function(const pA, pB: string): Integer
      begin
        Result:= CompareText(TPath.GetFileName(pA), TPath.GetFileName(pB));
      end));
    Assert.IsTrue(Names.Count > 0, 'fixture present');
    var Tgt: string:= TPath.Combine(FWork, pRule + '-' + TPath.GetFileName(Names[0]));
    TFile.Copy(Names[0], Tgt, True);
    var Before: string:= TFile.ReadAllText(Tgt);
    var Rows: TFixRows:= TFix.Rows(TDLEngine.Run(['lint', '--file', Tgt, '--fix', '--fix-rule', pRule, '--json', '--apply',
      '--no-backup', '--no-compile-gate'], FWork).StdOut); { the copy has another name than its unit: it cannot be compiled }
    var Applied: Integer:= 0;
    for var R: TFixRow in Rows.Items do
      if (R.Rule = pRule) and (R.Applied = ftTrue) then
        Inc(Applied);
    Assert.IsTrue(Applied >= 1, 'applied=true: ' + Rows.Summary);
    Assert.IsTrue(TFile.ReadAllText(Tgt) <> Before, 'the file changed');
  finally
    Names.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLFixAppliedAccountingTest);

end.
