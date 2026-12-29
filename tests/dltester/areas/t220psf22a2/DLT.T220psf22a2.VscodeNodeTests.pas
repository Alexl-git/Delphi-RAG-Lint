unit DLT.T220psf22a2.VscodeNodeTests;

/// <summary>Twin of run_vscode_node_tests.ps1: every editors\vscode\drag-lint\test\*.test.js runs as `node <file>` and must exit 0; an empty test directory is a failure, not a pass; without node on PATH the twin SKIPs (the runner exits 77).</summary>
/// <remarks>One test per Check of the runner (its labels are the file names). The two controls (a throwing test file fails, an empty directory fails) are the runner's -TestDir RED check made permanent: they run the same RunDir helper over scratch folders. A new *.test.js needs a new id in the registration below; the id 'every test file is covered by this twin' fails until it is added. Category t220psf22a2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_vscode_node_tests.ps1 twin.</summary>
  [TestFixture]
  [Category('t220psf22a2')]
  TDLT220psf22a2VscodeNodeTest = class
  strict private
    FRec: TC4Rec;
    FNoNode: Boolean;
  public
    /// <summary>Runs every test file once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1VscodeNodeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DLT.Process,
  DLT.Temp,
  DLT.Paths;

const
  TEST_DIR = 'editors\vscode\drag-lint\test';
  NO_FILES_ID = 'test files exist (an empty directory is not a pass)';
  COVERED_ID = 'every test file is covered by this twin';
  BAD_ID = 'CONTROL: a throwing test file fails';
  EMPTY_ID = 'CONTROL: an empty directory fails';

/// <summary>Runs every *.test.js of a folder as `node file`.</summary>
/// <param name="pNode">node.exe path.</param>
/// <param name="pDir">Folder.</param>
/// <param name="pWork">Working folder of the children.</param>
/// <param name="pExit">Receives file name -> node exit code.</param>
procedure RunDir(const pNode, pDir, pWork: string; pExit: TDictionary<string, Integer>);
begin
  if not TDirectory.Exists(pDir) then
    Exit;
  for var F: string in TDirectory.GetFiles(pDir, '*.test.js') do
    pExit.AddOrSetValue(TPath.GetFileName(F), TDLProcess.Run(pNode, [F], pWork).ExitCode);
end;

procedure TDLT220psf22a2VscodeNodeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Node: string:= FileSearch('node.exe', GetEnvironmentVariable('PATH'));
  FNoNode:= Node = '';
  if FNoNode then
    Exit;
  var Work: string:= TDLTemp.NewTestDir('t220psf22a2', 'vscodenode');
  TDirectory.CreateDirectory(Work);
  var Exits: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  var BadExits: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  var EmptyExits: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  try
    var Dir: string:= TDLPaths.Repo(TEST_DIR);
    RunDir(Node, Dir, Work, Exits);
    FRec.Add(NO_FILES_ID, Exits.Count > 0);
    var Known: TArray<string>:= TC4Registry.Ids('T1VscodeNodeCheck');
    var Covered: Boolean:= True;
    for var F: string in TDirectory.GetFiles(Dir, '*.test.js') do
    begin
      var Name: string:= TPath.GetFileName(F);
      FRec.Add(Name, Exits.ContainsKey(Name) and (Exits[Name] = 0), 'node exit ' + IntToStr(Exits[Name]));
      Covered:= Covered and TArray.Contains<string>(Known, Name);
    end;
    FRec.Add(COVERED_ID, Covered, 'a *.test.js is not listed in this twin');

    var Bad: string:= TPath.Combine(Work, 'bad');
    TDirectory.CreateDirectory(Bad);
    TFile.WriteAllText(TPath.Combine(Bad, 'bad.test.js'), 'throw new Error("control");', TEncoding.ASCII);
    RunDir(Node, Bad, Work, BadExits);
    FRec.Add(BAD_ID, BadExits.ContainsKey('bad.test.js') and (BadExits['bad.test.js'] <> 0));
    var Empty: string:= TPath.Combine(Work, 'empty');
    TDirectory.CreateDirectory(Empty);
    RunDir(Node, Empty, Work, EmptyExits);
    FRec.Add(EMPTY_ID, EmptyExits.Count = 0);
  finally
    EmptyExits.Free;
    BadExits.Free;
    Exits.Free;
    TDirectory.Delete(Work, True);
  end;
end;

procedure TDLT220psf22a2VscodeNodeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT220psf22a2VscodeNodeTest.T1VscodeNodeCheck(const pId: string);
begin
  if FNoNode then
    Assert.Pass('SKIP: node is not on PATH; the VS Code extension tests were not run')
  else
    FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1VscodeNodeCheck', [NO_FILES_ID, 'communities.test.js', 'context.test.js', 'deferredhover.test.js', 'disablerule.test.js', 'engineautoupdate.test.js', 'enginehold.test.js', 'enginestale.test.js', 'exceptionfacts.test.js', 'explorer.test.js', 'fixfinding.test.js', 'graphpage.test.js', 'installedengine.test.js', 'plannedstop.test.js', 'projectsettings.test.js', 'restartguard.test.js', 'serverargs.test.js', COVERED_ID, BAD_ID, EMPTY_ID]);
  TDUnitX.RegisterTestFixture(TDLT220psf22a2VscodeNodeTest);

end.