unit DLT.T2a2.AutofixApplyAccounting;

/// <summary>`lint-all --fix --apply` counts edits written (not fixable findings), plans and writes only inside the
/// project's ownRoots (a vendored unit in the same DB stays byte-identical, no .bak there), repairs the owned
/// file, and converges: a second pass skips nothing and finds nothing fixable.</summary>
/// <remarks>Twin of tests\autotest\run_autofix_apply_accounting.ps1 (14 checks -> 14 tests, same expectations).
/// Category t2a2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_autofix_apply_accounting.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a2')]
  TT2a2AutofixApplyAccountingTest = class
  strict private
    FWork: string;
    FAppPas: string;
    FVenDir: string;
    FIndexed: Boolean;
    FDry: string;
    FApplyOut: string;
    FApplied: Integer;
    FTouched: Integer;
    FSkipped: Integer;
    FVendorHashBefore: string;
    FVendorHashAfter: string;
    FOwnedText: string;
    FSecond: string;
    FSecondSkipped: Integer;
    FPlannedEdits: Integer;
    FBakExists: Boolean;
  public
    /// <summary>Stages the owned and vendored units, indexes both into one DB, runs dry run, apply and second pass.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The fixture DB exists.</summary>
    [Test] procedure FixtureIndexed;
    /// <summary>lint-all sees the owned drift.</summary>
    [Test] procedure LintAllSeesOwnedDrift;
    /// <summary>No planned edit targets the vendored root.</summary>
    [Test] procedure NoPlannedEditInVendor;
    /// <summary>The owned unit IS planned for repair.</summary>
    [Test] procedure OwnedUnitPlanned;
    /// <summary>Apply printed a parsable summary.</summary>
    [Test] procedure ApplyPrintedSummary;
    /// <summary>Applied is 0 when no file was touched.</summary>
    [Test] procedure AppliedZeroWhenNothingTouched;
    /// <summary>Apply counts EDITS WRITTEN, not fixable findings.</summary>
    [Test] procedure ApplyCountsEdits;
    /// <summary>First pass skipped nothing.</summary>
    [Test] procedure FirstPassSkippedNothing;
    /// <summary>First pass wrote the owned file.</summary>
    [Test] procedure FirstPassWroteOwnedFile;
    /// <summary>The vendored file is byte-identical after --apply.</summary>
    [Test] procedure VendorByteIdentical;
    /// <summary>No .bak was written into the vendored root.</summary>
    [Test] procedure NoBakInVendor;
    /// <summary>The stale fact is gone from the owned file.</summary>
    [Test] procedure StaleFactGone;
    /// <summary>Second pass converges: nothing left to skip.</summary>
    [Test] procedure SecondPassNothingSkipped;
    /// <summary>Second pass is idempotent: no fixable findings left.</summary>
    [Test] procedure SecondPassIdempotent;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  System.RegularExpressions,
  DLT.Engine,
  DLT.WorkDir,
  DLT.T2a2;

const
  SKIPPED_GROUP = 3;
  SUMMARY_RX = 'autofix: applied (\d+) (?:fix\(es\)|edit\(s\)) across (\d+) file\(s\)(?:, (\d+) skipped)?';

procedure TT2a2AutofixApplyAccountingTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2a2autofixacct');
  var ProjDir: string:= TPath.Combine(FWork, 'proj');
  FVenDir:= TPath.Combine(FWork, 'vendor');
  var DragDir: string:= TPath.Combine(ProjDir, '_D-RAG');
  TDirectory.CreateDirectory(DragDir);
  TDirectory.CreateDirectory(FVenDir);
  FAppPas:= TPath.Combine(ProjDir, 'App.pas');
  var VenPas: string:= TPath.Combine(FVenDir, 'Vendor.pas');
  TDLWorkDir.WriteAsciiCrlf(FAppPas, TT2.Join([
    'unit App;',
    '',
    'interface',
    '',
    '/// <summary>Does the first thing.</summary>',
    '/// <remarks>',
    '/// <!-- drag-lint:auto BEGIN -->',
    '/// Calls: NoSuchRoutineOne',
    '/// <!-- drag-lint:auto END -->',
    '/// </remarks>',
    'procedure AlphaOne;',
    '',
    '/// <summary>Does the second thing.</summary>',
    '/// <remarks>',
    '/// <!-- drag-lint:auto BEGIN -->',
    '/// Calls: NoSuchRoutineTwo',
    '/// <!-- drag-lint:auto END -->',
    '/// </remarks>',
    'procedure AlphaTwo;',
    '',
    '/// <summary>Does the third thing.</summary>',
    '/// <remarks>',
    '/// <!-- drag-lint:auto BEGIN -->',
    '/// Calls: NoSuchRoutineThree',
    '/// <!-- drag-lint:auto END -->',
    '/// </remarks>',
    'procedure AlphaThree;',
    '',
    'implementation',
    '',
    'procedure Helper;',
    'begin',
    'end;',
    '',
    'procedure AlphaOne;',
    'begin',
    '  Helper;',
    'end;',
    '',
    'procedure AlphaTwo;',
    'begin',
    '  Helper;',
    'end;',
    '',
    'procedure AlphaThree;',
    'begin',
    '  Helper;',
    'end;',
    '',
    'end.'
    ]));
  TDLWorkDir.WriteAsciiCrlf(VenPas, TT2.Join([
    'unit Vendor;',
    '',
    'interface',
    '',
    '/// <summary>A vendored routine nobody here owns.</summary>',
    '/// <remarks>',
    '/// <!-- drag-lint:auto BEGIN -->',
    '/// Calls: NoSuchVendorRoutine',
    '/// <!-- drag-lint:auto END -->',
    '/// </remarks>',
    'procedure VendorOne;',
    '',
    'implementation',
    '',
    'procedure VendorHelper;',
    'begin',
    'end;',
    '',
    'procedure VendorOne;',
    'begin',
    '  VendorHelper;',
    'end;',
    '',
    'end.'
    ]));
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(ProjDir, 'App.dproj'), '<Project/>');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(DragDir, 'drag-lint-project.json'), '{ "ownRoots": ["."] }');
  var Db: string:= TPath.Combine(DragDir, 'App.sqlite');
  TDLEngine.Run(['index', ProjDir, '--db', Db], FWork);
  TDLEngine.Run(['index', FVenDir, '--db', Db], FWork);
  FIndexed:= TFile.Exists(Db);
  var Rep: string:= TPath.Combine(FWork, 'report.txt');
  FVendorHashBefore:= THashSHA2.GetHashStringFromFile(VenPas);
  FDry:= TDLEngine.Run(['lint-all', '--db', Db, '--output', Rep, '--fix'], FWork).Both;
  FApplyOut:= TDLEngine.Run(['lint-all', '--db', Db, '--output', Rep, '--fix', '--apply', '--no-compile-gate'], FWork).Both;
  FApplied:= -1;
  FTouched:= -1;
  FSkipped:= 0;
  var M: TMatch:= TRegEx.Match(FApplyOut, SUMMARY_RX, [roIgnoreCase]);
  if M.Success then
  begin
    FApplied:= StrToInt(M.Groups[1].Value);
    FTouched:= StrToInt(M.Groups[2].Value);
    FSkipped:= (if (M.Groups.Count > SKIPPED_GROUP) and (M.Groups[SKIPPED_GROUP].Value <> '') then StrToInt(M.Groups[SKIPPED_GROUP].Value) else 0);
  end;
  FPlannedEdits:= TT2.CountRx(FDry, '(?m)^  (?:delete lines|insert after line|insert at L|replace L)');
  FVendorHashAfter:= THashSHA2.GetHashStringFromFile(VenPas);
  FBakExists:= TFile.Exists(TPath.Combine(FVenDir, 'Vendor.pas.bak'));
  FOwnedText:= TFile.ReadAllText(FAppPas);
  TDLEngine.Run(['index', ProjDir, '--db', Db], FWork);
  FSecond:= TDLEngine.Run(['lint-all', '--db', Db, '--output', Rep, '--fix', '--apply', '--no-compile-gate'], FWork).Both;
  FSecondSkipped:= 0;
  M:= TRegEx.Match(FSecond, SUMMARY_RX, [roIgnoreCase]);
  if M.Success and (M.Groups.Count > SKIPPED_GROUP) and (M.Groups[SKIPPED_GROUP].Value <> '') then
    FSecondSkipped:= StrToInt(M.Groups[SKIPPED_GROUP].Value);
end;

procedure TT2a2AutofixApplyAccountingTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TT2a2AutofixApplyAccountingTest.FixtureIndexed;
begin
  Assert.IsTrue(FIndexed, 'fixture DB written');
end;

procedure TT2a2AutofixApplyAccountingTest.LintAllSeesOwnedDrift;
begin
  Assert.IsTrue(TT2.Rx(FDry, 'autofix: \d+ fixable finding'), FDry);
end;

procedure TT2a2AutofixApplyAccountingTest.NoPlannedEditInVendor;
begin
  Assert.IsFalse(TT2.Rx(FDry, 'Vendor\.pas'), 'a command that reports a root as skipped must not offer to write into it');
end;

procedure TT2a2AutofixApplyAccountingTest.OwnedUnitPlanned;
begin
  Assert.IsTrue(TT2.Rx(FDry, 'App\.pas'), FDry);
end;

procedure TT2a2AutofixApplyAccountingTest.ApplyPrintedSummary;
begin
  Assert.IsTrue(FApplied >= 0, FApplyOut);
end;

procedure TT2a2AutofixApplyAccountingTest.AppliedZeroWhenNothingTouched;
begin
  Assert.IsFalse((FTouched = 0) and (FApplied > 0), 'reporting work that was not done is worse than reporting none');
end;

procedure TT2a2AutofixApplyAccountingTest.ApplyCountsEdits;
begin
  Assert.AreEqual(FPlannedEdits, FApplied, 'summary vs the edits the plan held');
end;

procedure TT2a2AutofixApplyAccountingTest.FirstPassSkippedNothing;
begin
  Assert.AreEqual(0, FSkipped, FApplyOut);
end;

procedure TT2a2AutofixApplyAccountingTest.FirstPassWroteOwnedFile;
begin
  Assert.IsTrue(FTouched >= 1, FApplyOut);
end;

procedure TT2a2AutofixApplyAccountingTest.VendorByteIdentical;
begin
  Assert.AreEqual(FVendorHashBefore, FVendorHashAfter, 'autofix must never write outside the project it was aimed at');
end;

procedure TT2a2AutofixApplyAccountingTest.NoBakInVendor;
begin
  Assert.IsFalse(FBakExists, 'Vendor.pas.bak written');
end;

procedure TT2a2AutofixApplyAccountingTest.StaleFactGone;
begin
  Assert.IsFalse(TT2.Rx(FOwnedText, 'NoSuchRoutineOne'), 'the repair must actually repair');
end;

procedure TT2a2AutofixApplyAccountingTest.SecondPassNothingSkipped;
begin
  Assert.AreEqual(0, FSecondSkipped, 'a skip that survives a reindex is unrepairable by any command');
end;

procedure TT2a2AutofixApplyAccountingTest.SecondPassIdempotent;
begin
  Assert.IsTrue(TT2.Rx(FSecond, 'autofix: no fixable findings'), FSecond);
end;

initialization
  TDUnitX.RegisterTestFixture(TT2a2AutofixApplyAccountingTest);

end.
