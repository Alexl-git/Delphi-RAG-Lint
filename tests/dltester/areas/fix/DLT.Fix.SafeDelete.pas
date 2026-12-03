unit DLT.Fix.SafeDelete;

/// <summary>`safe-delete --name X`: refuses a referenced symbol, proposes the deletion of an unreferenced one in the
/// dry run, and --apply removes the body.</summary>
/// <remarks>Twin of tests\refactor\run_safe_delete.ps1 (3 checks + 1 positive control for the apply -> 4 tests).
/// Category fix.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_safe_delete.ps1 twin.</summary>
  [TestFixture]
  [Category('fix')]
  TDLFixSafeDeleteTest = class
  strict private
    FWork: string;
    FRefText: string;
    FRefRc: Integer;
    FDry: string;
    FBefore: string;
    FAfter: string;
  public
    /// <summary>Runs the refusal, the dry run and the apply once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>refuses delete of a referenced symbol.</summary>
    [Test] procedure RefusesReferenced;
    /// <summary>dry-run proposes deleting NeverCalled.</summary>
    [Test] procedure DryRunProposesDelete;
    /// <summary>positive control: the fixture body is there before the apply.</summary>
    [Test] procedure FixtureHasBody;
    /// <summary>apply removed the NeverCalled implementation body.</summary>
    [Test] procedure ApplyRemovedBody;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.WorkDir,
  DLT.FX;

const
  SRC = 'tests\refactor\safedelete';
  BODY = 'Writeln(''dead'')';

procedure TDLFixSafeDeleteTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('safedelete');
  var Db: string:= TPath.Combine(FWork, 'safedelete.sqlite');
  TFX.Index(TFX.Fixture(SRC), Db, FWork);
  var R: TDLRunResult:= TDLEngine.Run(['safe-delete', '--name', 'Used.IsCalled', '--db', Db], FWork);
  FRefText:= R.Both;
  FRefRc:= R.ExitCode;
  FDry:= TDLEngine.Run(['safe-delete', '--name', 'Dead.NeverCalled', '--db', Db], FWork).StdOut;
  var Tmp: string:= TPath.Combine(FWork, 'apply');
  TDirectory.CreateDirectory(Tmp);
  var T: string:= TDLWorkDir.CopyInto(TFX.Fixture(SRC + '\Dead.pas'), Tmp);
  FBefore:= TFile.ReadAllText(T);
  var Db2: string:= TPath.Combine(FWork, 'safedelete2.sqlite');
  TFX.Index(Tmp, Db2, FWork);
  TDLEngine.Run(['safe-delete', '--name', 'Dead.NeverCalled', '--apply', '--no-compile-gate', '--no-backup', '--db', Db2],
    FWork);
  FAfter:= TFile.ReadAllText(T);
end;

procedure TDLFixSafeDeleteTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLFixSafeDeleteTest.RefusesReferenced;
begin
  Assert.IsTrue(TRegEx.IsMatch(FRefText, 'refuse|referenced|in use|cannot', [roIgnoreCase]) and (FRefRc <> 0),
    Format('exit %d: %s', [FRefRc, FRefText]));
end;

procedure TDLFixSafeDeleteTest.DryRunProposesDelete;
begin
  Assert.IsTrue(TRegEx.IsMatch(FDry, 'delete lines', [roIgnoreCase]), FDry);
end;

procedure TDLFixSafeDeleteTest.FixtureHasBody;
begin
  Assert.IsTrue(FBefore.Contains(BODY), 'positive control: the fixture holds the dead body');
end;

procedure TDLFixSafeDeleteTest.ApplyRemovedBody;
begin
  Assert.IsFalse(TRegEx.IsMatch(FAfter, 'Writeln\(''dead''\)', [roIgnoreCase]), FAfter);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLFixSafeDeleteTest);

end.
