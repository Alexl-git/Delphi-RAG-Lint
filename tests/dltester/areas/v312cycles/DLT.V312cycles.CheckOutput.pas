unit DLT.V312cycles.CheckOutput;

/// <summary>The build that checks a fix leaves the project's own output alone: no exe, bpl, dcp, dcu, resource or project file is written,
/// and no build event runs. What cannot be moved is refused with its name and the switch --build-in-project.</summary>
/// <remarks>Every test writes a project with the unit of tests\fixtures\refactor\gatefix, puts files of its own into the output folders, runs
/// `lint --fix --apply --project` and compares content and time of every file before and after. The tests that compile hold a TT4eDcc slot and
/// pass with a SKIP text without rsvars.bat. Category v312cycles.</remarks>

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework;

type
  /// <summary>One project shape for each test.</summary>
  [TestFixture]
  [Category('v312cycles')]
  TDLTV312cyclesCheckOutputTest = class
  strict private
    FTemp, FDir, FSaid: string;
    FBefore: TDictionary<string, string>;
    function Path(const pName: string): string;
    procedure Write(const pName: string; const pLines: TArray<string>);
    procedure WriteProject(const pName, pMain, pUnit, pMore, pItems: string; pPackage: Boolean = False);
    procedure WriteProgram(const pName, pMore, pItems: string; const pTop: TArray<string> = nil);
    function Snapshot: TDictionary<string, string>;
    /// <summary>Indexes the project, runs the fix and says what was written beside the fixed unit; '' = nothing.</summary>
    function Changed(const pProject: string; const pMore: TArray<string> = nil): string;
    function IsFixed: Boolean;
    function CanBuild: Boolean;
  public
    /// <summary>Makes the work folder with the unit the fix is for.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A program with version information, a resource list, a resource script and build events: nothing beside the fixed unit is
    /// written, the events do not run, and the run says so.</summary>
    [Test] procedure Program_WithEventsAndResources;
    /// <summary>A package with folders of its own for bpl, dcp and C++ files.</summary>
    [Test] procedure Package_OwnFolders;
    /// <summary>A package that needs another one, whose dcp lies in the output folder only: it is still found.</summary>
    [Test] procedure Package_NeedsOneFromTheOutputFolder;
    /// <summary>A project file as Delphi 2010 wrote it, without platforms.</summary>
    [Test] procedure Delphi2010_ProjectFile;
    /// <summary>Compiler switches of the project's own that name an output folder: refused, with the switch to use.</summary>
    /// <param name="pSwitches">The value of DCC_AdditionalSwitches.</param>
    /// <param name="pRefused">Is it refused?</param>
    [Test]
    [TestCase('Exe', '-E..\elsewhere,True')]
    [TestCase('Dcu', '-W- -N0"C:\elsewhere",True')]
    [TestCase('NoFolder', '-W- -NSVcl -$O-,False')]
    procedure OwnSwitches(const pSwitches: string; pRefused: Boolean);
    /// <summary>A build step in the project file that writes: refused when the build runs it, else not.</summary>
    /// <param name="pTarget">The attributes of the target.</param>
    /// <param name="pRefused">Is it refused?</param>
    [Test]
    [TestCase('AfterBuild', 'Name="Ship" AfterTargets="Build",True')]
    [TestCase('NotPartOfTheBuild', 'Name="Ship",False')]
    procedure OwnBuildStep(const pTarget: string; pRefused: Boolean);
    /// <summary>A program without a .dproj, and project files older than msbuild: refused before anything runs, nothing written.</summary>
    /// <param name="pKind">Which one.</param>
    [Test]
    [TestCase('DprAlone', 'dpr')]
    [TestCase('Delphi5', 'dof')]
    [TestCase('Delphi2007', '2007')]
    procedure Unbuildable_NothingWritten(const pKind: string);
    /// <summary>--build-in-project builds as the project says: the program is written into its folder and the events run. This is also the
    /// proof that the other tests can see a written file.</summary>
    [Test] procedure Switch_BuildsInTheProject;
  end;

implementation

uses
  System.Classes,
  System.Hash,
  System.IOUtils,
  System.StrUtils,
  System.SysUtils,
  DLT.Engine,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.Temp;

const
  GATEFIX = 'tests\fixtures\refactor\gatefix';
  FIXED_UNIT = 'GfUnit.pas';
  RULE = 'redundant-as-tobject';
  FIX_LINE = '27';
  OUT_FOLDER = 'Win64\Debug';
  SKIP_TEXT = 'SKIP: no rsvars.bat';
  SWITCH = '--build-in-project';

function TDLTV312cyclesCheckOutputTest.Path(const pName: string): string;
begin
  Result:= TPath.Combine(FDir, pName);
end;

procedure TDLTV312cyclesCheckOutputTest.Write(const pName: string; const pLines: TArray<string>);
begin
  TDirectory.CreateDirectory(ExtractFilePath(Path(pName)));
  TFile.WriteAllText(Path(pName), string.Join(#13#10, pLines) + #13#10, TEncoding.ASCII);
end;

procedure TDLTV312cyclesCheckOutputTest.Setup;
begin
  FTemp:= TDLTemp.NewTestDir('v312cycles', 'CheckOutput');
  FDir:= TPath.Combine(FTemp, 'shop');
  TDirectory.CreateDirectory(FDir);
  TFile.Copy(TPath.Combine(TDLPaths.Repo(GATEFIX), FIXED_UNIT), Path(FIXED_UNIT));
end;

procedure TDLTV312cyclesCheckOutputTest.TearDown;
begin
  FreeAndNil(FBefore);
  TDLTemp.DeleteTree(FTemp);
end;

function TDLTV312cyclesCheckOutputTest.CanBuild: Boolean;
begin
  Result:= TT4eDcc.Available;
  if not Result then
    Assert.Pass(SKIP_TEXT);
end;

procedure TDLTV312cyclesCheckOutputTest.WriteProject(const pName, pMain, pUnit, pMore, pItems: string; pPackage: Boolean);
begin
  var Text:= TFile.ReadAllText(TPath.Combine(TDLPaths.Repo(GATEFIX), 'GfDemo.dproj'));
  Text:= Text.Replace('GfDemo.dpr', pMain).Replace('>GfDemo<', '>' + pName + '<').Replace('<DCC_E>false</DCC_E>', '<DCC_E>false</DCC_E>' + pMore)
    .Replace('<DCCReference Include="GfUnit.pas"/>', '<DCCReference Include="' + pUnit + '"/>' + pItems);
  if pPackage then
    Text:= Text.Replace('<AppType>Console</AppType>', '<AppType>Package</AppType>').Replace('<DCC_E>false</DCC_E>',
      '<GenPackage>true</GenPackage><GenDll>true</GenDll><DCC_BplOutput>.\bpl</DCC_BplOutput><DCC_DcpOutput>.\dcp</DCC_DcpOutput>');
  TFile.WriteAllText(Path(pName + '.dproj'), Text);
end;

procedure TDLTV312cyclesCheckOutputTest.WriteProgram(const pName, pMore, pItems: string; const pTop: TArray<string>);
begin
  WriteProject(pName, pName + '.dpr', FIXED_UNIT, pMore, pItems);
  Write(pName + '.dpr', ['program ' + pName + ';', '{$APPTYPE CONSOLE}'] + pTop + ['uses GfUnit in ''GfUnit.pas'';', 'begin', '  RunAll;', 'end.']);
  Write(OUT_FOLDER + '\' + pName + '.exe', ['the program the user built']);
  Write(OUT_FOLDER + '\GfUnit.dcu', ['the dcu the user built']);
end;

function TDLTV312cyclesCheckOutputTest.Snapshot: TDictionary<string, string>;
begin
  Result:= TDictionary<string, string>.Create;
  for var F in TDirectory.GetFiles(FDir, '*', TSearchOption.soAllDirectories) do
    if not SameText(ExtractFileName(F), FIXED_UNIT) then
      Result.Add(F.Substring(FDir.Length + 1), THashSHA2.GetHashStringFromFile(F) + ' ' + FloatToStr(TFile.GetLastWriteTimeUtc(F)));
end;

function TDLTV312cyclesCheckOutputTest.Changed(const pProject: string; const pMore: TArray<string>): string;
begin
  Result:= '';
  var Db:= TPath.Combine(FTemp, 'p.sqlite');
  TDLEngine.Run(['index', '--project', Path(pProject), '--db', Db, '--library-db', 'none'], FTemp);
  FBefore:= Snapshot;
  var Args: TArray<string>:= ['lint', '--in', Path(FIXED_UNIT), '--db', Db, '--enable', RULE, '--fix', '--fix-rule', RULE, '--fix-line', FIX_LINE, '--apply',
    '--no-backup', '--rsvars', T4E_RSVARS, '--platform', 'win64', '--project', Path(pProject)];
  FSaid:= TT4eDcc.GatedRun(TDLPaths.EngineExe, Args + pMore, FTemp).Both;
  var After:= Snapshot;
  try
    for var Name in After.Keys do
    begin
      var Old: string;
      if not FBefore.TryGetValue(Name, Old) then
        Result:= Result + 'new ' + Name + '; '
      else if Old <> After[Name] then
        Result:= Result + 'changed ' + Name + '; ';
    end;
    for var Name in FBefore.Keys do
      if not After.ContainsKey(Name) then
        Result:= Result + 'gone ' + Name + '; ';
  finally
    After.Free;
  end;
end;

function TDLTV312cyclesCheckOutputTest.IsFixed: Boolean;
begin
  Result:= not TFile.ReadAllText(Path(FIXED_UNIT)).Contains('Take(P as TObject)');
end;

procedure TDLTV312cyclesCheckOutputTest.Program_WithEventsAndResources;
begin
  if not CanBuild then
    Exit;
  WriteProgram('Shop', '<VerInfo_IncludeVerInfo>true</VerInfo_IncludeVerInfo><VerInfo_AutoIncVersion>true</VerInfo_AutoIncVersion>' +
    '<VerInfo_Keys>FileVersion=1.0.0.0;ProductName=Shop</VerInfo_Keys><PreBuildEvent>echo x&gt;"$(MSBuildProjectDirectory)\pre.txt"</PreBuildEvent>' +
    '<PostBuildEvent>echo x&gt;"$(MSBuildProjectDirectory)\post.txt"</PostBuildEvent>',
    '<RcCompile Include="texts.rc"><Form>texts.res</Form></RcCompile><RcItem Include="data.txt"><ResourceType>RCDATA</ResourceType><ResourceId>DATA1</ResourceId></RcItem>',
    ['{$R *.res}', '{$R *.dres}', '{$R ''texts.res'' ''texts.rc''}']);
  Write('texts.rc', ['STRINGTABLE', 'BEGIN', '  1000, "x"', 'END']);
  Write('data.txt', ['hello']);
  Assert.AreEqual('', Changed('Shop.dproj'), FSaid);
  Assert.IsTrue(IsFixed, FSaid);
  Assert.Contains(FSaid, 'PreBuildEvent, PostBuildEvent');
  Assert.Contains(FSaid, SWITCH);
end;

procedure TDLTV312cyclesCheckOutputTest.Package_OwnFolders;
begin
  if not CanBuild then
    Exit;
  WriteProject('Parts', 'Parts.dpk', FIXED_UNIT, '<DCC_CBuilderOutput>All</DCC_CBuilderOutput>', '', True);
  Write('Parts.dpk', ['package Parts;', '{$R *.res}', '{$IMPLICITBUILD OFF}', 'requires rtl;', 'contains GfUnit in ''GfUnit.pas'';', 'end.']);
  Write('bpl\Parts.bpl', ['the package the user built']);
  Write('dcp\Parts.dcp', ['the dcp the user built']);
  Assert.AreEqual('', Changed('Parts.dproj'), FSaid);
  Assert.IsTrue(IsFixed, FSaid);
end;

procedure TDLTV312cyclesCheckOutputTest.Package_NeedsOneFromTheOutputFolder;
begin
  if not CanBuild then
    Exit;
  Write('UBase.pas', ['unit UBase;', 'interface', 'const', '  BaseLevel = 5;', 'implementation', 'end.']);
  WriteProject('BasePack', 'BasePack.dpk', 'UBase.pas', '', '', True);
  Write('BasePack.dpk', ['package BasePack;', '{$IMPLICITBUILD OFF}', 'requires rtl;', 'contains UBase in ''UBase.pas'';', 'end.']);
  WriteProject('Parts', 'Parts.dpk', FIXED_UNIT, '', '', True);
  Write('Parts.dpk', ['package Parts;', '{$IMPLICITBUILD OFF}', 'requires rtl, BasePack;', 'contains GfUnit in ''GfUnit.pas'';', 'end.']);
  TT4eDcc.MsBuild(Path('BasePack.dproj'), 'Debug', 'Win64');
  Assert.IsTrue(TFile.Exists(Path('dcp\BasePack.dcp')), 'control: the first package is built');
  Assert.AreEqual('', Changed('Parts.dproj'), FSaid);
  Assert.IsTrue(IsFixed, FSaid);
end;

procedure TDLTV312cyclesCheckOutputTest.Delphi2010_ProjectFile;
begin
  if not CanBuild then
    Exit;
  WriteProgram('Shop', '', '');
  Write('bin\Shop.exe', ['the program the user built']);
  Write('Shop.dproj', ['<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">', '<PropertyGroup>',
    '<ProjectGuid>{7B2E4D63-A2C8-4E4F-9F31-6D8B3CAE2F56}</ProjectGuid><ProjectVersion>12.0</ProjectVersion><MainSource>Shop.dpr</MainSource>',
    '<Config Condition="''$(Config)''==''''">Debug</Config><DCC_DCCCompiler>DCC32</DCC_DCCCompiler><Base>True</Base></PropertyGroup>',
    '<PropertyGroup Condition="''$(Base)''!=''''"><DCC_ExeOutput>bin</DCC_ExeOutput><DCC_DcuOutput>dcu</DCC_DcuOutput>',
    '<DCC_DependencyCheckOutputName>bin\Shop.exe</DCC_DependencyCheckOutputName></PropertyGroup>',
    '<ItemGroup><DelphiCompile Include="Shop.dpr"><MainSource>MainSource</MainSource></DelphiCompile><DCCReference Include="GfUnit.pas"/></ItemGroup>',
    '<Import Project="$(BDS)\Bin\CodeGear.Delphi.Targets" Condition="Exists(''$(BDS)\Bin\CodeGear.Delphi.Targets'')"/>', '</Project>']);
  Assert.AreEqual('', Changed('Shop.dproj'), FSaid);
  Assert.IsTrue(IsFixed, FSaid);
end;

procedure TDLTV312cyclesCheckOutputTest.OwnSwitches(const pSwitches: string; pRefused: Boolean);
begin
  if not CanBuild then
    Exit;
  WriteProgram('Shop', '<DCC_AdditionalSwitches>' + pSwitches + '</DCC_AdditionalSwitches>', '');
  Assert.AreEqual('', Changed('Shop.dproj'), FSaid);
  Assert.AreEqual(not pRefused, IsFixed, FSaid);
  Assert.AreEqual(pRefused, FSaid.Contains('own-output'), FSaid);
  Assert.AreEqual(pRefused, FSaid.Contains(SWITCH), FSaid);
end;

procedure TDLTV312cyclesCheckOutputTest.OwnBuildStep(const pTarget: string; pRefused: Boolean);
begin
  if not CanBuild then
    Exit;
  WriteProgram('Shop', '', '');
  var Text:= TFile.ReadAllText(Path('Shop.dproj'));
  TFile.WriteAllText(Path('Shop.dproj'), Text.Replace('</Project>', '<Target ' + pTarget + '><Exec Command="echo x&gt;shipped.txt"/></Target></Project>'));
  Assert.AreEqual('', Changed('Shop.dproj'), FSaid);
  Assert.AreEqual(not pRefused, IsFixed, FSaid);
  Assert.AreEqual(pRefused, FSaid.Contains('own-output'), FSaid);
end;

procedure TDLTV312cyclesCheckOutputTest.Unbuildable_NothingWritten(const pKind: string);
begin
  if not CanBuild then
    Exit;
  WriteProgram('Shop', '', '');
  var Project:= 'Shop.dproj';
  if pKind = '2007' then
    Write(Project, ['<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">', '<PropertyGroup><MainSource>Shop.dpr</MainSource>',
      '<Configuration Condition=" ''$(Configuration)'' == '''' ">Debug</Configuration><DCC_DependencyCheckOutputName>Shop.exe</DCC_DependencyCheckOutputName>',
      '</PropertyGroup>', '<PropertyGroup Condition=" ''$(Configuration)'' == ''Debug'' "><DCC_ExeOutput>' + OUT_FOLDER + '</DCC_ExeOutput>',
      '</PropertyGroup>', '<Import Project="$(MSBuildBinPath)\Borland.Delphi.Targets"/>',
      '<ItemGroup><DelphiCompile Include="Shop.dpr"><MainSource>MainSource</MainSource></DelphiCompile><DCCReference Include="GfUnit.pas"/></ItemGroup>', '</Project>'])
  else
  begin
    TFile.Delete(Path(Project));
    Project:= 'Shop.dpr';
    if pKind = 'dof' then
    begin
      Write('Shop.dof', ['[FileVersion]', 'Version=5.0', '[Directories]', 'OutputDir=' + OUT_FOLDER, 'UnitOutputDir=' + OUT_FOLDER]);
      Write('Shop.cfg', ['-E"' + OUT_FOLDER + '"', '-N"' + OUT_FOLDER + '"']);
    end;
  end;
  Assert.AreEqual('', Changed(Project), FSaid);
  Assert.IsFalse(IsFixed, FSaid);
  if pKind <> '2007' then
    Assert.Contains(FSaid, 'has no .dproj');
end;

procedure TDLTV312cyclesCheckOutputTest.Switch_BuildsInTheProject;
begin
  if not CanBuild then
    Exit;
  WriteProgram('Shop', '<PostBuildEvent>echo x&gt;"$(MSBuildProjectDirectory)\post.txt"</PostBuildEvent>', '');
  var Written:= Changed('Shop.dproj', [SWITCH]);
  Assert.Contains(Written, 'changed ' + OUT_FOLDER + '\Shop.exe');
  Assert.Contains(Written, 'new post.txt');
  Assert.IsTrue(IsFixed, FSaid);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312cyclesCheckOutputTest);

end.