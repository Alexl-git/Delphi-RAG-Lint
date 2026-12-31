unit DLT.V315reporest.Warnings;

/// <summary>2.15: the warning about different values names what differs: datasets, grids or labels.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.V315reporest.Base;

type
  /// <summary>read-dfm dry runs; each test looks at the warning.</summary>
  [TestFixture]
  [Category('v315reporest')]
  TDLV315WarningsTest = class(TDLV315RestBase)
  public
    /// <summary>Two persistent fields state two captions.</summary>
    [Test] procedure Datasets;
    /// <summary>Two labels state two captions.</summary>
    [Test] procedure Labels;
    /// <summary>Two grid columns state two captions.</summary>
    [Test] procedure Grids;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.Paths;

procedure TDLV315WarningsTest.Datasets;
var
  VR: TDLRunResult;
begin
  VR := RunRepo(['read-dfm', '--dfm', 'uTwo.dfm', '--direction', 'dfm-to-repo']);
  Assert.Contains(VR.Both, 'PARTS.COLOR DISPLAY_LABEL: datasets disagree:', VR.Both);
end;

procedure TDLV315WarningsTest.Labels;
var
  VR: TDLRunResult;
begin
  VR := RunRepo(['read-dfm', '--dfm', 'uLabels.dfm', '--direction', 'dfm-to-repo']);
  Assert.Contains(VR.Both, 'PARTS.SHAPE DISPLAY_LABEL: labels disagree:', VR.Both);
end;

procedure TDLV315WarningsTest.Grids;
var
  VR: TDLRunResult;
begin
  TFile.Copy(TDLPaths.Repo('tests\fixtures\fieldrepo\caption314\uGrids.dfm'), TPath.Combine(FDir, 'uGrids.dfm'));
  Exec('INSERT INTO "DL_FIELDS_INFO" ("TABLE_NAME", "FIELD_NAME", "FIELD_KIND") VALUES (''PARTS'', ''FINISH'', 1)');
  VR := RunRepo(['read-dfm', '--dfm', 'uGrids.dfm', '--direction', 'dfm-to-repo']);
  Assert.Contains(VR.Both, 'PARTS.FINISH DISPLAY_LABEL: grids disagree:', VR.Both);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV315WarningsTest);

end.
