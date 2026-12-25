unit DLT.V270instdoc27.AskBareTargets;

/// <summary>ask path, touches-tables and event-wiring with a bare name: a unique one is answered, an ambiguous one is
/// refused with its candidates (all three read a bare name as not in the index).</summary>
/// <remarks>Black box: the engine is SPAWNED against one small project it indexes first. Category v270instdoc27.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Process;

type
  /// <summary>Bare names in the questions that look symbols up by qualified name.</summary>
  [TestFixture]
  [Category('v270instdoc27')]
  TDLV270AskBareTargetsTest = class
  private
    FFolder: string;
    FDb: string;
    function Ask(const pQuestion, pTarget: string; const pMore: TArray<string> = []): TDLProcResult;
  public
    [SetupFixture] procedure SetupFixture;
    /// <summary>path: both ends given bare, in another case, give the path between the two routines.</summary>
    [Test] procedure PathTakesBareEnds;
    /// <summary>path: a bare end that two units declare is refused and both are listed.</summary>
    [Test] procedure PathNamesTheCandidates;
    /// <summary>path: the same routine once bare and once qualified is refused as one routine.</summary>
    [Test] procedure PathSeesOneRoutineTwice;
    /// <summary>Control: a name no unit declares is still refused as not in the index.</summary>
    [Test] procedure UnknownNameIsStillRefused;
    /// <summary>touches-tables: a bare routine name gives its table.</summary>
    [Test] procedure TouchesTablesTakesABareName;
    /// <summary>event-wiring: a bare form class gives its handlers.</summary>
    [Test] procedure EventWiringTakesABareName;
    /// <summary>control-flow (and the other questions with the shared member resolution): the case of a name does not matter.</summary>
    [Test] procedure ControlFlowIgnoresCase;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Temp;

const
  CALLS_PAS = 'unit Calls;'#13#10'interface'#13#10'procedure FirstStep;'#13#10'procedure LastStep;'#13#10'procedure Shared;'#13#10 +
    'implementation'#13#10'procedure Shared;'#13#10'begin'#13#10'end;'#13#10'procedure LastStep;'#13#10'begin'#13#10'end;'#13#10 +
    'procedure MiddleStep;'#13#10'begin'#13#10'  LastStep;'#13#10'end;'#13#10'procedure FirstStep;'#13#10'begin'#13#10'  MiddleStep;'#13#10'end;'#13#10'end.'#13#10;
  OTHER_PAS = 'unit Other;'#13#10'interface'#13#10'procedure Shared;'#13#10'implementation'#13#10'procedure Shared;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10;
  SQL_PAS = 'unit Loads;'#13#10'interface'#13#10'uses FireDAC.Comp.Client;'#13#10'procedure LoadCustomers(Q: TFDQuery);'#13#10'implementation'#13#10 +
    'procedure LoadCustomers(Q: TFDQuery);'#13#10'begin'#13#10'  Q.SQL.Text := ''SELECT NAME FROM CUSTOMER'';'#13#10'  Q.Open;'#13#10'end;'#13#10'end.'#13#10;
  FORM_PAS = 'unit MainForm;'#13#10'interface'#13#10'uses Vcl.Forms, Vcl.StdCtrls;'#13#10'type'#13#10'  TMainWindow = class(TForm)'#13#10 +
    '    RunButton: TButton;'#13#10'    procedure RunButtonClick(Sender: TObject);'#13#10'  end;'#13#10'var'#13#10'  MainWindow: TMainWindow;'#13#10 +
    'implementation'#13#10'{$R *.dfm}'#13#10'procedure TMainWindow.RunButtonClick(Sender: TObject);'#13#10'begin'#13#10'end;'#13#10'end.'#13#10;
  FORM_DFM = 'object MainWindow: TMainWindow'#13#10'  Caption = ''Main'''#13#10'  object RunButton: TButton'#13#10'    Caption = ''Run'''#13#10 +
    '    OnClick = RunButtonClick'#13#10'  end'#13#10'end'#13#10;

procedure TDLV270AskBareTargetsTest.SetupFixture;

  procedure Put(const pName, pText: string);
  begin
    TFile.WriteAllText(TPath.Combine(FFolder, pName), pText, TEncoding.ASCII);
  end;

var
  Project: string;
  Indexed: TDLProcResult;
begin
  FFolder := TDLTemp.NewTestDir('v270instdoc27ask', 'targets');
  Put('Calls.pas', CALLS_PAS);
  Put('Other.pas', OTHER_PAS);
  Put('Loads.pas', SQL_PAS);
  Put('MainForm.pas', FORM_PAS);
  Put('MainForm.dfm', FORM_DFM);
  Put('App.dpr', 'program App;'#13#10'begin'#13#10'end.'#13#10);
  Put('App.dproj', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup>' +
    '<MainSource>App.dpr</MainSource></PropertyGroup><ItemGroup><DCCReference Include="Calls.pas"/>' +
    '<DCCReference Include="Other.pas"/><DCCReference Include="Loads.pas"/>' +
    '<DCCReference Include="MainForm.pas"><Form>MainWindow</Form></DCCReference></ItemGroup></Project>');
  Project := TPath.Combine(FFolder, 'App.dproj');
  FDb := TPath.Combine(FFolder, 'App.sqlite');
  Indexed := TDLProcess.Run(TDLPaths.EngineExe, ['index', '--project', Project, '--db', FDb], FFolder);
  Assert.AreEqual(0, Indexed.ExitCode, Indexed.Both);
end;

function TDLV270AskBareTargetsTest.Ask(const pQuestion, pTarget: string; const pMore: TArray<string>): TDLProcResult;
var
  Args: TArray<string>;
begin
  Args := ['ask', pQuestion, '--target', pTarget, '--db', FDb, '--out-root', TPath.Combine(FFolder, 'out'), '--plain'];
  Result := TDLProcess.Run(TDLPaths.EngineExe, Args + pMore, FFolder);
end;

procedure TDLV270AskBareTargetsTest.PathTakesBareEnds;
var
  Run: TDLProcResult;
begin
  Run := Ask('path', 'firststep', ['--to', 'LastStep']);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  Assert.Contains(Run.StdOut, 'MiddleStep');
end;

procedure TDLV270AskBareTargetsTest.PathNamesTheCandidates;
var
  Run: TDLProcResult;
begin
  Run := Ask('path', 'FirstStep', ['--to', 'Shared']);
  Assert.AreEqual(1, Run.ExitCode, Run.Both);
  Assert.Contains(Run.Both, 'Shared is ambiguous');
  Assert.Contains(Run.Both, 'Calls.Shared at');
  Assert.Contains(Run.Both, 'Other.Shared at');
end;

procedure TDLV270AskBareTargetsTest.PathSeesOneRoutineTwice;
var
  Run: TDLProcResult;
begin
  Run := Ask('path', 'FirstStep', ['--to', 'Calls.FirstStep']);
  Assert.AreEqual(1, Run.ExitCode, Run.Both);
  Assert.Contains(Run.Both, 'name two different routines');
end;

procedure TDLV270AskBareTargetsTest.UnknownNameIsStillRefused;
var
  Run: TDLProcResult;
begin
  Run := Ask('path', 'NoSuchRoutine', ['--to', 'Calls.LastStep']);
  Assert.AreEqual(1, Run.ExitCode, Run.Both);
  Assert.Contains(Run.Both, 'NoSuchRoutine is not in this index');
end;

procedure TDLV270AskBareTargetsTest.TouchesTablesTakesABareName;
var
  Run: TDLProcResult;
begin
  Run := Ask('touches-tables', 'LoadCustomers');
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  Assert.Contains(Run.StdOut, 'CUSTOMER');
end;

procedure TDLV270AskBareTargetsTest.EventWiringTakesABareName;
var
  Run: TDLProcResult;
begin
  Run := Ask('event-wiring', 'TMainWindow');
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  Assert.Contains(Run.StdOut, 'RunButtonClick');
end;

procedure TDLV270AskBareTargetsTest.ControlFlowIgnoresCase;
var
  Run: TDLProcResult;
begin
  Run := Ask('control-flow', 'firststep');
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  Assert.Contains(Run.StdOut, 'MiddleStep');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV270AskBareTargetsTest);

end.
