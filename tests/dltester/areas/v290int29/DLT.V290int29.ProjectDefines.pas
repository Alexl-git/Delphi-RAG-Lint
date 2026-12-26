unit DLT.V290int29.ProjectDefines;

/// <summary>DCC_Define in a PropertyGroup without a Condition, and the defines of the project in a compile check.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.Process;

type
  /// <summary>DprojEffectiveDefines over small .dproj texts, and check-unit with a unit that needs a define of its project.</summary>
  [TestFixture]
  [Category('v290int29')]
  TDLProjectDefinesTest = class
  strict private
    FDir: string;
    function CheckUnit(const pDproj: string): TDLProcResult;
  public
    /// <summary>Creates the scratch folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A group without a Condition counts for every configuration and platform.</summary>
    [Test] procedure GroupWithoutConditionCounts;
    /// <summary>MSBuild reads the file from the top: a later group without $(DCC_Define) replaces, one with it adds.</summary>
    [Test] procedure OrderOfTheFileDecides;
    /// <summary>A group with a Condition on Config or Platform alone counts when it holds.</summary>
    [Test] procedure ConfigAndPlatformConditions;
    /// <summary>A group whose Condition is on something else stays out.</summary>
    [Test] procedure OtherConditionStaysOut;
    /// <summary>check-unit compiles with the defines of the project: clean with the define, an error without it.</summary>
    [Test] procedure CheckUnitHasTheDefinesOfTheProject;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.Preprocess.Profile,
  DLT.Paths,
  DLT.WorkDir;

const
  CHECK_MS = 180000;
  PLAIN = '<PropertyGroup><DCC_Define>EVERYWHERE</DCC_Define></PropertyGroup>';
  BASE_ADDS = '<PropertyGroup Condition="''$(Base)''!=''''"><DCC_Define>INBASE;$(DCC_Define)</DCC_Define></PropertyGroup>';
  BASE_REPLACES = '<PropertyGroup Condition="''$(Base)''!=''''"><DCC_Define>INBASE</DCC_Define></PropertyGroup>';
  LATER_ADDS = '<PropertyGroup><DCC_Define>$(DCC_Define);LAST</DCC_Define></PropertyGroup>';
  OTHER = '<PropertyGroup Condition="''$(Farm)''==''1''"><DCC_Define>ONFARM;$(DCC_Define)</DCC_Define></PropertyGroup>';
  NEEDS_DEFINE = 'unit uNeeds;'#13#10'interface'#13#10'implementation'#13#10'{$IFNDEF SHOP_BUILD}'#13#10'procedure Broken;'#13#10'begin'#13#10 +
    '  NoSuchRoutine;'#13#10'end;'#13#10'{$ENDIF}'#13#10'end.'#13#10;

function Defines(const pGroups: string): string;
begin
  Result:= '';
  for var D: TDprojDefine in DprojEffectiveDefines('<Project>' + pGroups + '</Project>', 'Win64', 'Debug') do Result:= Result + D.Name + ' ';
  Result:= Result.TrimRight;
end;

procedure TDLProjectDefinesTest.Setup;
begin
  FDir:= TDLWorkDir.New('v290int29');
end;

procedure TDLProjectDefinesTest.TearDown;
begin
  TDLWorkDir.Drop(FDir);
end;

procedure TDLProjectDefinesTest.GroupWithoutConditionCounts;
begin
  Assert.AreEqual('EVERYWHERE', Defines(PLAIN));
  Assert.AreEqual('EVERYWHERE INBASE', Defines(PLAIN + BASE_ADDS));
end;

procedure TDLProjectDefinesTest.OrderOfTheFileDecides;
begin
  Assert.AreEqual('INBASE', Defines(PLAIN + BASE_REPLACES), 'the later group replaces');
  Assert.AreEqual('INBASE LAST', Defines(BASE_REPLACES + LATER_ADDS), 'a group behind the configurations adds');
  Assert.AreEqual('EVERYWHERE', Defines(BASE_REPLACES + PLAIN), 'a group behind the configurations replaces');
end;

procedure TDLProjectDefinesTest.ConfigAndPlatformConditions;
const
  GROUP = '<PropertyGroup Condition="%s"><DCC_Define>%s;$(DCC_Define)</DCC_Define></PropertyGroup>';
begin
  Assert.AreEqual('ONDEBUG', Defines(Format(GROUP, ['''$(Config)''==''Debug''', 'ONDEBUG']) + Format(GROUP, ['''$(Config)''==''Release''', 'ONRELEASE'])));
  Assert.AreEqual('ON64', Defines(Format(GROUP, ['''$(Config)|$(Platform)''==''Debug|Win64''', 'ON64']) +
    Format(GROUP, ['''$(Config)|$(Platform)''==''Debug|Win32''', 'ON32'])));
  Assert.AreEqual('CONFIG', Defines(BASE_REPLACES + PLAIN + '<PropertyGroup Condition="''$(Cfg_1)''!=''''"><DCC_Define>CONFIG</DCC_Define></PropertyGroup>'),
    'a group between two of the configurations stands where it is written');
end;

procedure TDLProjectDefinesTest.OtherConditionStaysOut;
begin
  Assert.AreEqual('INBASE', Defines(OTHER + BASE_REPLACES));
  Assert.AreEqual('EVERYWHERE', Defines(PLAIN + OTHER));
end;

function TDLProjectDefinesTest.CheckUnit(const pDproj: string): TDLProcResult;
begin
  var Db: string:= TPath.Combine(FDir, 'shop.sqlite');
  var Proj: string:= TPath.Combine(FDir, 'Shop.dproj');
  TFile.WriteAllText(Proj, '<Project>' + pDproj + '<ItemGroup><DCCReference Include="uNeeds.pas"/></ItemGroup></Project>', TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(FDir, 'uNeeds.pas'), NEEDS_DEFINE, TEncoding.ASCII);
  TDLProcess.Run(TDLPaths.EngineExe, ['index', FDir, '--db', Db], FDir, CHECK_MS);
  Result:= TDLProcess.Run(TDLPaths.EngineExe, ['check-unit', TPath.Combine(FDir, 'uNeeds.pas'), '--project', Proj, '--platform', 'win64', '--db', Db], FDir, CHECK_MS);
end;

procedure TDLProjectDefinesTest.CheckUnitHasTheDefinesOfTheProject;
begin
  Assert.Contains(CheckUnit('').Both, 'NoSuchRoutine', 'control: without the define the unit does not compile');
  var R: TDLProcResult:= CheckUnit('<PropertyGroup Condition="''$(Base)''!=''''"><DCC_Define>SHOP_BUILD;$(DCC_Define)</DCC_Define></PropertyGroup>');
  Assert.AreEqual(0, R.ExitCode, R.Both);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLProjectDefinesTest);

end.
