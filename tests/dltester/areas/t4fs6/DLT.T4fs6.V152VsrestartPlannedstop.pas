unit DLT.T4fs6.V152VsrestartPlannedstop;

/// <summary>Twin of run_v152_VSRESTART_plannedstop.ps1 (1.52 lane VSRESTART): a planned stop of the VS Code language client (Restart Language Server /
/// Update Engine Copy Now) logs no error lines and never spends the crash-restart budget. The static pins: both stop paths of extension.js go
/// through `await stopClientPlanned()`, the client uses the shared wrapped output channel, the error handler is wrapped by the plannedstop gate,
/// and the engine LSP Run loop ends on shutdown (`while not FShuttingDown do`).</summary>
/// <remarks>6 tests, 1:1 with the runner's Check lines, including `node available` and `plannedstop.test.js passes` (the real node.exe is
/// spawned; the check needs exit 0 and the text `all assertions passed`). Category t4fs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_VSRESTART_plannedstop.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs6')]
  TDLT4fs6V152VsrestartPlannedstopTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V152VsrestartPlannedstopCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Paths,
  DLT.Process,
  DLT.T4fs6.Common;

const
  ID_N = 'node available';
  ID_T = 'plannedstop.test.js passes';
  ID_A = 'extension.js: both stop paths go through stopClientPlanned';
  ID_B = 'extension.js: client uses the shared wrapped channel';
  ID_C = 'extension.js: error handler wrapped by the gate';
  ID_D = 'engine: shutdown ends the Run loop (FShuttingDown) and Run is followed by Result := 0';
  MIN_STOP_PATHS = 2;

procedure TDLT4fs6V152VsrestartPlannedstopTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Node: Boolean:= TS6.NodeFound;
  FRec.Add(ID_N, Node, 'node did not answer --version');
  if Node then
  begin
    var R: TDLProcResult:= TS6.NodeRun([TDLPaths.Repo('editors\vscode\drag-lint\test\plannedstop.test.js')]);
    FRec.Add(ID_T, (R.ExitCode = 0) and R.Both.Contains('all assertions passed'), Trim(R.Both));
  end;
  var Ext: string:= TS6.Repo('editors\vscode\drag-lint\extension.js');
  var Srv: string:= TS6.Repo('src\lsp\DRagLint.LSP.Server.pas');
  FRec.Add(ID_A, TS6.Count(Ext, 'await stopClientPlanned\(\)') >= MIN_STOP_PATHS, 'stops=' + IntToStr(TS6.Count(Ext, 'await stopClientPlanned\(\)')));
  FRec.Add(ID_B, TS6.Has(Ext, 'outputChannel: sharedClientChannel\(\)'));
  FRec.Add(ID_C, TS6.Has(Ext, 'plannedstop\.wrapErrorHandler'));
  FRec.Add(ID_D, TS6.Has(Srv, 'while not FShuttingDown do'));
end;

procedure TDLT4fs6V152VsrestartPlannedstopTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs6V152VsrestartPlannedstopTest.T1V152VsrestartPlannedstopCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1V152VsrestartPlannedstopCheck', [ID_N, ID_T, ID_A, ID_B, ID_C, ID_D]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs6V152VsrestartPlannedstopTest);

end.
