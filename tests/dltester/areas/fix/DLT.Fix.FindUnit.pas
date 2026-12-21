unit DLT.Fix.FindUnit;

/// <summary>`find-unit --name X --in F`: the dry run proposes the unit, the JSON edit set is non-empty, --apply adds
/// the unit to a uses clause, and an already-used or unresolved name is a clean no-op.</summary>
/// <remarks>Twin of tests\refactor\run_find_unit.ps1 (7 checks -> 7 tests, same expectations, 2.1 PSFR4:
/// the last two runner checks are asserted with their exit codes and messages). Category fix.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_find_unit.ps1 twin.</summary>
  [TestFixture]
  [Category('fix')]
  TDLFixFindUnitTest = class
  strict private
    FWork: string;
    FDry: string;
    FJsonRows: Integer;
    FAfter: string;
    FAgain: string;
    FAgainExit: Integer;
    FNone: string;
    FNoneExit: Integer;
  public
    /// <summary>Indexes the fixtures and runs the dry run, json, apply and no-op once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>dry-run proposes adding Lib.</summary>
    [Test] procedure DryRunProposesLib;
    /// <summary>json edit set non-empty.</summary>
    [Test] procedure JsonNonEmpty;
    /// <summary>apply added Lib to a uses clause.</summary>
    [Test] procedure ApplyAddedLib;
    /// <summary>apply kept it compilable-looking (uses ... ;).</summary>
    [Test] procedure ApplyKeptUsesShape;
    /// <summary>already-used unit: reports 'already in the uses clause', exit 0.</summary>
    [Test] procedure AlreadyUsedReportsExitZero;
    /// <summary>unresolved symbol: 'Could not resolve', exit 1, proposes no unit.</summary>
    [Test] procedure UnresolvedExitsOne;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Engine,
  DLT.WorkDir,
  DLT.Fix.Common,
  DLT.FX;

const
  SRC = 'tests\refactor\findunit';

procedure TDLFixFindUnitTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('findunit');
  var Db: string:= TPath.Combine(FWork, 'findunit.sqlite');
  TFX.Index(TFX.Fixture(SRC), Db, FWork);
  var Target: string:= TFX.Fixture(SRC + '\Target.pas');
  FDry:= TDLEngine.Run(['find-unit', '--name', 'TWidget', '--in', Target, '--db', Db], FWork).StdOut;
  var Root: TJSONValue:= TFix.JsonFrom(TDLEngine.Run(['find-unit', '--name', 'TWidget', '--in', Target, '--json', '--db', Db],
    FWork).StdOut, '[');
  try
    if Root is TJSONArray then
      FJsonRows:= TJSONArray(Root).Count;
  finally
    Root.Free;
  end;
  var Tmp: string:= TPath.Combine(FWork, 'apply');
  TDirectory.CreateDirectory(Tmp);
  for var F: string in TDirectory.GetFiles(TFX.Fixture(SRC), '*.pas') do
    TDLWorkDir.CopyInto(F, Tmp);
  var Db2: string:= TPath.Combine(FWork, 'findunit2.sqlite');
  TFX.Index(Tmp, Db2, FWork);
  var T: string:= TPath.Combine(Tmp, 'Target.pas');
  TDLEngine.Run(['find-unit', '--name', 'TWidget', '--in', T, '--apply', '--no-compile-gate', '--no-backup', '--db', Db2],
    FWork);
  FAfter:= TFile.ReadAllText(T);
  TFX.Index(Tmp, Db2, FWork);
  var Again: TDLRunResult:= TDLEngine.Run(['find-unit', '--name', 'TWidget', '--in', T, '--db', Db2], FWork);
  FAgain:= Again.StdOut + Again.StdErr;
  FAgainExit:= Again.ExitCode;
  var None: TDLRunResult:= TDLEngine.Run(['find-unit', '--name', 'TNoSuchTypeAnywhere', '--in', Target, '--db', Db], FWork);
  FNone:= None.StdOut + None.StdErr;
  FNoneExit:= None.ExitCode;
end;

procedure TDLFixFindUnitTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLFixFindUnitTest.DryRunProposesLib;
begin
  Assert.IsTrue(TRegEx.IsMatch(FDry, 'Lib'), FDry);
end;

procedure TDLFixFindUnitTest.JsonNonEmpty;
begin
  Assert.IsTrue(FJsonRows >= 1, 'json edit rows: ' + IntToStr(FJsonRows));
end;

procedure TDLFixFindUnitTest.ApplyAddedLib;
begin
  Assert.IsTrue(TRegEx.IsMatch(FAfter, '\bLib\b'), FAfter);
end;

procedure TDLFixFindUnitTest.ApplyKeptUsesShape;
begin
  Assert.IsTrue(TRegEx.IsMatch(FAfter, 'uses[^;]*Lib[^;]*;'), FAfter);
end;

procedure TDLFixFindUnitTest.AlreadyUsedReportsExitZero;
begin
  Assert.IsTrue(TRegEx.IsMatch(FAgain, 'already in the uses clause') and (FAgainExit = 0),
    Format('exit %d: %s', [FAgainExit, FAgain]));
end;

procedure TDLFixFindUnitTest.UnresolvedExitsOne;
begin
  Assert.IsTrue(TRegEx.IsMatch(FNone, 'Could not resolve') and (FNoneExit = 1) and not TRegEx.IsMatch(FNone, 'insert at'),
    Format('exit %d: %s', [FNoneExit, FNone]));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLFixFindUnitTest);

end.
