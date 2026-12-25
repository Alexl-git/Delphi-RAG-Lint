unit DLT.V270instdoc27.AskBareName;

/// <summary>ask who-calls with a bare routine name: one symbol of that name is answered, several are refused with
/// their qualified names.</summary>
/// <remarks>Black box: the engine is SPAWNED against a project it indexes first. Category v270instdoc27.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Bare names in ask who-calls.</summary>
  [TestFixture]
  [Category('v270instdoc27')]
  TDLV270AskBareNameTest = class
  public
    /// <summary>A bare name with one symbol and one caller is answered (it read "is not in this index").</summary>
    [Test] procedure UniqueBareNameIsAnswered;
    /// <summary>A bare name of two routines is refused as ambiguous and both are listed.</summary>
    [Test] procedure AmbiguousBareNameListsTheCandidates;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.Temp;

/// <summary>A unit with Twice and a caller of it.</summary>
function UnitText(const pUnit, pCaller: string): string;
begin
  Result := Format('unit %0:s;'#13#10'interface'#13#10'function Twice(pValue: Integer): Integer;'#13#10 +
    'function %1:s: Integer;'#13#10'implementation'#13#10'function Twice(pValue: Integer): Integer;'#13#10 +
    'begin'#13#10'  Result := pValue * 2;'#13#10'end;'#13#10'function %1:s: Integer;'#13#10'begin'#13#10 +
    '  Result := Twice(2);'#13#10'end;'#13#10'end.'#13#10, [pUnit, pCaller]);
end;

/// <summary>Indexes a project of the given units and asks who calls Twice.</summary>
function AskTwice(const pTest: string; const pUnits: TArray<string>): TDLProcResult;
var
  Folder: string;
  UnitName: string;
  Refs: TArray<string>;
  Project: string;
  Db: string;
  Indexed: TDLProcResult;
begin
  Folder := TDLTemp.NewTestDir('v270instdoc27ask', pTest);
  Refs := [];
  for UnitName in pUnits do
  begin
    TFile.WriteAllText(TPath.Combine(Folder, UnitName + '.pas'), UnitText(UnitName, 'Call' + UnitName), TEncoding.ASCII);
    Refs := Refs + ['<DCCReference Include="' + UnitName + '.pas"/>'];
  end;
  TFile.WriteAllText(TPath.Combine(Folder, 'App.dpr'), 'program App;'#13#10'begin'#13#10'end.'#13#10, TEncoding.ASCII);
  Project := TPath.Combine(Folder, 'App.dproj');
  TFile.WriteAllText(Project, '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">' +
    '<PropertyGroup><MainSource>App.dpr</MainSource></PropertyGroup><ItemGroup>' + string.Join('', Refs) + '</ItemGroup></Project>',
    TEncoding.ASCII);
  Db := TPath.Combine(Folder, 'App.sqlite');
  Indexed := TDLProcess.Run(TDLPaths.EngineExe, ['index', '--project', Project, '--db', Db], Folder);
  Assert.AreEqual(0, Indexed.ExitCode, Indexed.Both);
  Result := TDLProcess.Run(TDLPaths.EngineExe,
    ['ask', 'who-calls', '--target', 'Twice', '--db', Db, '--out-root', TPath.Combine(Folder, 'out'), '--plain'], Folder);
end;

procedure TDLV270AskBareNameTest.UniqueBareNameIsAnswered;
var
  Run: TDLProcResult;
begin
  Run := AskTwice('unique', TArray<string>.Create('Unit1'));
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  Assert.Contains(Run.StdOut, 'Unit1.CallUnit1');
end;

procedure TDLV270AskBareNameTest.AmbiguousBareNameListsTheCandidates;
var
  Run: TDLProcResult;
begin
  Run := AskTwice('ambiguous', TArray<string>.Create('Unit1', 'Unit2'));
  Assert.AreNotEqual(0, Run.ExitCode, Run.Both);
  Assert.Contains(Run.Both, 'ambiguous');
  Assert.Contains(Run.Both, 'Unit1.Twice');
  Assert.Contains(Run.Both, 'Unit2.Twice');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV270AskBareNameTest);

end.
