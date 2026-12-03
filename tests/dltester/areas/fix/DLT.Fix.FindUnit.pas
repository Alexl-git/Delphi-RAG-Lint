unit DLT.Fix.FindUnit;

/// <summary>`find-unit --name X --in F`: the dry run proposes the unit, the JSON edit set is non-empty, --apply adds
/// the unit to a uses clause, and an already-used or unresolved name is a clean no-op.</summary>
/// <remarks>Twin of tests\refactor\run_find_unit.ps1 (5 checks -> 5 tests). The old runner's last check
/// (`$LASTEXITCODE -ne $null`) can never fail; the twin asserts what it names: the verb returns without an escaped
/// exception. Category fix.</remarks>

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
    FNoopEscaped: string;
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
    /// <summary>already-used or unresolved is a clean no-op (no crash).</summary>
    [Test] procedure UnresolvedIsCleanNoOp;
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
  FNoopEscaped:= TDLEngine.Run(['find-unit', '--name', 'TObject', '--in', Target, '--db', Db], FWork).Escaped;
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

procedure TDLFixFindUnitTest.UnresolvedIsCleanNoOp;
begin
  Assert.AreEqual('', FNoopEscaped, 'an exception escaped the verb');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLFixFindUnitTest);

end.
