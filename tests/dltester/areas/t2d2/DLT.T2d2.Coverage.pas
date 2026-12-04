unit DLT.T2d2.Coverage;

/// <summary>`selftest coverage` classifies every folder of a tree against the manifest sections: a folder under
/// section A is indexed by A, one under B by B, a "- Copy" folder is excluded, a folder no section names is
/// flagged unassigned.</summary>
/// <remarks>Twin of tests\autotest\run_coverage.ps1 (4 checks -> 4 tests). Category t2d2. Reads the repo
/// fixture tests\fixtures\coverage in place (read-only).</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_coverage.ps1 twin.</summary>
  [TestFixture]
  [Category('t2d2')]
  TDLT2d2CoverageTest = class
  strict private
    FOut: string;
  public
    /// <summary>Runs selftest coverage once over the fixture tree.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>inA is indexed by section A.</summary>
    [Test] procedure InA_IndexedByA;
    /// <summary>inB is indexed by section B.</summary>
    [Test] procedure InB_IndexedByB;
    /// <summary>The "- Copy" folder is excluded.</summary>
    [Test] procedure Copy_Excluded;
    /// <summary>A folder no section names is flagged unassigned.</summary>
    [Test] procedure Unassigned_Flagged;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.FX,
  DLT.T2d1.Common;

procedure TDLT2d2CoverageTest.SetupFixture;
begin
  var Cfg: string:= TFX.Fixture('tests\fixtures\coverage\cov.drag-lint.json');
  var Root: string:= TFX.Fixture('tests\fixtures\coverage\tree');
  FOut:= TDLEngine.Run(['selftest', 'coverage', '--config', Cfg, '--root', Root], TPath.GetDirectoryName(Cfg)).Both;
end;

procedure TDLT2d2CoverageTest.InA_IndexedByA;
begin
  Assert.IsTrue(TDA.Rx(FOut, 'inA\s+indexed\s+A'), FOut);
end;

procedure TDLT2d2CoverageTest.InB_IndexedByB;
begin
  Assert.IsTrue(TDA.Rx(FOut, 'inB\s+indexed\s+B'), FOut);
end;

procedure TDLT2d2CoverageTest.Copy_Excluded;
begin
  Assert.IsTrue(TDA.Rx(FOut, 'oldstuff - Copy\s+excluded'), FOut);
end;

procedure TDLT2d2CoverageTest.Unassigned_Flagged;
begin
  Assert.IsTrue(TDA.Rx(FOut, 'unassigned\s+unassigned'), FOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2d2CoverageTest);

end.
