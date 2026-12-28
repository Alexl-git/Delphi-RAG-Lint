unit DLT.V312cycles.LeafUnit;

/// <summary>The leaf unit `cycles --fix` writes compiles by itself and is found: a type keeps its forward declaration and the switches it stands
/// under (E2003, E2004), and a package lists the new unit (F2613). Each found on a real code base.</summary>
/// <remarks>Two units use each other in their implementation; two interfaces that name each other and two enumerations with the same element move.
/// The shape is built by hand first. The tests hold a TT4eDcc slot and pass with a SKIP text without rsvars.bat. Category v312cycles.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Types that can only move together with what stands around them.</summary>
  [TestFixture]
  [Category('v312cycles')]
  TDLTV312cyclesLeafUnitTest = class
  strict private
    FTemp, FSaid: string;
    function Path(const pName: string): string;
    procedure WriteLines(const pName: string; const pLines: TArray<string>);
    procedure WriteUnits(const pFolder: string);
    procedure WriteProject(const pMain, pFolder: string);
    function Builds: Boolean;
    procedure FixAndBuild;
  public
    /// <summary>Makes the folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A program: the leaf unit has `IFixture = interface;` before its user and `{$SCOPEDENUMS ON}` before the enumerations; a switch inside
    /// a closed `{$IF} .. {$IFEND}` does not count.</summary>
    [Test] procedure Program_ForwardAndSwitches;
    /// <summary>A package with its units in a folder: the package file and the project file list the leaf unit with that folder.</summary>
    [Test] procedure Package_ListsTheUnit;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  DLT.Engine,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.Temp;

const
  PROJECT_FIXTURE = 'tests\fixtures\cyclefix\hubsurface\HubSurface.dproj';
  PROJECT_FILE = 'LfApp.dproj';
  LEAF_UNIT = 'LfB.Untangle.pas';
  UNIT_FOLDER = 'source\';

function TDLTV312cyclesLeafUnitTest.Path(const pName: string): string;
begin
  Result:= TPath.Combine(FTemp, pName);
end;

procedure TDLTV312cyclesLeafUnitTest.Setup;
begin
  FTemp:= TDLTemp.NewTestDir('v312cycles', 'LeafUnit');
end;

procedure TDLTV312cyclesLeafUnitTest.TearDown;
begin
  TDLTemp.DeleteTree(FTemp);
end;

procedure TDLTV312cyclesLeafUnitTest.WriteLines(const pName: string; const pLines: TArray<string>);
begin
  TFile.WriteAllText(Path(pName), string.Join(#13#10, pLines) + #13#10, TEncoding.ASCII);
end;

procedure TDLTV312cyclesLeafUnitTest.WriteUnits(const pFolder: string);
begin
  TDirectory.CreateDirectory(Path(pFolder));
  WriteLines(pFolder + 'LfA.pas', ['unit LfA;', '', 'interface', '', 'function Depth: Integer;', '', 'implementation', '', 'uses', '  LfB;', '',
    'function Weigh(const pFixture: IFixture; pLevel: TLevel; pOutcome: TOutcome): Integer;', 'begin', '  Result:= Ord(pLevel) + Ord(pOutcome);',
    '  if pFixture <> nil then Inc(Result, pFixture.First.Number);', 'end;', '', 'function Depth: Integer;', 'begin',
    '  Result:= Weigh(nil, TLevel.Error, TOutcome.Error);', 'end;', '', 'end.']);
  WriteLines(pFolder + 'LfB.pas', ['unit LfB;', '', 'interface', '', '{$SCOPEDENUMS ON}', '{$IF CompilerVersion < 20}', '{$SCOPEDENUMS OFF}', '{$IFEND}', '', 'type', '  TLevel = (Info, Error);', '',
    '  TOutcome = (Pass, Error);', '{$SCOPEDENUMS OFF}', '', '  IFixture = interface;', '', '  ITest = interface', '    function Fixture: IFixture;',
    '    function Number: Integer;', '  end;', '', '  IFixture = interface', '    function First: ITest;', '  end;', '', 'procedure Go;', '',
    'implementation', '', 'uses', '  LfA;', '', 'procedure Go;', 'begin', '  if Depth = 0 then Halt(1);', 'end;', '', 'end.']);
end;

procedure TDLTV312cyclesLeafUnitTest.WriteProject(const pMain, pFolder: string);
begin
  var Text:= TFile.ReadAllText(TDLPaths.Repo(PROJECT_FIXTURE)).Replace('HubSurface.dpr', pMain).Replace('HubSurface', 'LfApp')
    .Replace('HubMain.pas', pFolder + 'LfA.pas').Replace('HubSpokeA.pas', pFolder + 'LfB.pas');
  for var Name in ['HubSpokeB', 'HubSpokeC'] do
    Text:= Text.Replace('        <DCCReference Include="' + Name + '.pas"/>'#13#10, '');
  Assert.DoesNotContain(Text, 'HubSpoke', 'control: the project names the two units only');
  if pMain.EndsWith('.dpk') then
    Text:= Text.Replace('</AppType>', '</AppType><GenPackage>true</GenPackage><GenDll>true</GenDll>').Replace('>Console<', '>Package<');
  TFile.WriteAllText(Path(PROJECT_FILE), Text);
end;

function TDLTV312cyclesLeafUnitTest.Builds: Boolean;
begin
  Result:= TT4eDcc.MsBuild(Path(PROJECT_FILE), 'Debug', 'Win64').StdOut.Contains('BUILD_EXITCODE=0');
end;

procedure TDLTV312cyclesLeafUnitTest.FixAndBuild;
begin
  Assert.IsTrue(Builds, 'control: the shape builds before');
  TDLEngine.Run(['index', '--project', Path(PROJECT_FILE), '--db', Path('h.sqlite'), '--library-db', 'none'], FTemp);
  FSaid:= TT4eDcc.GatedRun(TDLPaths.EngineExe, ['cycles', '--fix', '--no-hub-surface', '--cycle', '1', '--apply', '--project', Path(PROJECT_FILE), '--db',
    Path('h.sqlite'), '--library-db', 'none', '--platform', 'win64', '--rsvars', T4E_RSVARS], FTemp).Both;
  Assert.Contains(FSaid, 'compile ok');
  Assert.DoesNotContain(FSaid, 'F2092');
  Assert.IsTrue(Builds, 'the result builds');
end;

procedure TDLTV312cyclesLeafUnitTest.Program_ForwardAndSwitches;
begin
  if not TT4eDcc.Available then
  begin
    Assert.Pass('SKIP: no rsvars.bat');
    Exit;
  end;
  WriteUnits('');
  WriteLines('LfApp.dpr', ['program LfApp;', '', '{$APPTYPE CONSOLE}', '', 'uses', '  LfA in ''LfA.pas'',', '  LfB in ''LfB.pas'';', '', 'begin', '  Go;', 'end.']);
  WriteProject('LfApp.dpr', '');
  FixAndBuild;
  var Leaf:= TFile.ReadAllText(Path(LEAF_UNIT));
  Assert.IsTrue(Leaf.IndexOf('IFixture = interface;') < Leaf.IndexOf('ITest = interface'), Leaf);
  Assert.IsTrue((Leaf.IndexOf('{$SCOPEDENUMS ON}') > 0) and (Leaf.IndexOf('{$SCOPEDENUMS ON}') < Leaf.IndexOf('TLevel =')), Leaf);
  Assert.DoesNotContain(TFile.ReadAllText(Path('LfB.pas')), 'IFixture = interface;');
end;

procedure TDLTV312cyclesLeafUnitTest.Package_ListsTheUnit;
begin
  if not TT4eDcc.Available then
  begin
    Assert.Pass('SKIP: no rsvars.bat');
    Exit;
  end;
  WriteUnits(UNIT_FOLDER);
  WriteLines('LfApp.dpk', ['package LfApp;', '', '{$IMPLICITBUILD OFF}', '', 'requires', '  rtl;', '', 'contains', '  LfA in ''source\LfA.pas'',',
    '  LfB in ''source\LfB.pas'';', '', 'end.']);
  WriteProject('LfApp.dpk', UNIT_FOLDER);
  FixAndBuild;
  Assert.Contains(TFile.ReadAllText(Path('LfApp.dpk')), 'LfB.Untangle in ''source\' + LEAF_UNIT + '''');
  Assert.Contains(TFile.ReadAllText(Path(PROJECT_FILE)), 'Include="source\' + LEAF_UNIT + '"');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312cyclesLeafUnitTest);

end.
