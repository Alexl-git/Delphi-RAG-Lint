unit DLT.T2a1.ArgwriteSourceDriftGuard;

/// <summary>A source file shortened on disk between the parse and the `argwrites` stage (a test gate holds the engine
/// there) must not kill the index pass with a Range check error; an untouched unit keeps its field argout row; the
/// ungated control gives the same row.</summary>
/// <remarks>Twin of tests\autotest\run_argwrite_source_drift_guard.ps1 (4 checks -> 4 tests, same expectations). The gated
/// index runs in a SPAWNED engine on a worker task with DRAGLINT_TEST_GATE_argwrites set in this process (inherited by the
/// child); the test thread waits for the engine's `argwrites.reached` marker, rewrites uA.pas, then writes `argwrites.go`.
/// Category t2a1.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_argwrite_source_drift_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a1')]
  TDLT2a1ArgwriteSourceDriftGuardTest = class
  strict private
    FWork: string;
    FReached: Boolean;
    FDriftExit: Integer;
    FDriftErr: string;
    FDriftRows: string;
    FCtlExit: Integer;
    FCtlRows: string;
    procedure NewFixture(const pDir: string);
    function FieldRows(const pDb: string): string;
  public
    /// <summary>Runs the gated drift index and the ungated control.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>D1 the engine reached gate argwrites (seam present).</summary>
    [Test] procedure D1GateReached;
    /// <summary>D2 a source shortened at the gate does not kill the pass.</summary>
    [Test] procedure D2DriftDoesNotKillPass;
    /// <summary>D3 POSITIVE CONTROL untouched uB keeps its field argout row (FCount).</summary>
    [Test] procedure D3UntouchedKeepsFieldRow;
    /// <summary>D4 CONTROL (no gate): exit 0 and the same FCount row.</summary>
    [Test] procedure D4ControlNoGate;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Diagnostics,
  System.Threading,
  Winapi.Windows,
  DLT.Process,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T2a1,
  DLT.FX;

const
  GATE_VAR = 'DRAGLINT_TEST_GATE_argwrites';
  GATE_WAIT_S = 120;
  POLL_MS = 100;
  INDEX_TIMEOUT_MS = 180000;

var
  GLongRead: string;

procedure TDLT2a1ArgwriteSourceDriftGuardTest.NewFixture(const pDir: string);
begin
  TDirectory.CreateDirectory(pDir);
  TT2a1.PutLines(TPath.Combine(pDir, 'uA.pas'), ['unit uA;', '', 'interface', '', 'type', '  TFoo = class', '  private', '    FValue: Integer;', '  public',
    '    function Get: Integer;', '  end;', '', 'implementation', '', 'function TFoo.Get: Integer;', 'begin', GLongRead, 'end;', '', 'end.']);
  TT2a1.PutLines(TPath.Combine(pDir, 'uB.pas'), ['unit uB;', '', 'interface', '', 'type', '  TBar = class', '  private', '    FCount: Integer;', '  public',
    '    procedure Go;', '  end;', '', 'procedure Bump(var X: Integer);', '', 'implementation', '',
    'procedure Bump(var X: Integer);', 'begin', '  Inc(X);', 'end;', '', 'procedure TBar.Go;', 'begin',
    '  Bump(FCount);', 'end;', '', 'end.']);
  TT2a1.PutLines(TPath.Combine(pDir, 'Fx.dpr'), ['program Fx;', '', 'uses', '  uA in ''uA.pas'',', '  uB in ''uB.pas'';', '', 'begin', 'end.']);
end;

function TDLT2a1ArgwriteSourceDriftGuardTest.FieldRows(const pDb: string): string;
begin
  var R:= TFX.Sql(pDb, FWork, 'SELECT dst_name FROM data_flows WHERE dst_kind = ''field'' AND src_kind = ''argout''');
  Result:= '';
  for var I: Integer:= 0 to R.RowCount - 1 do
    Result:= Result + (if Result = '' then '' else ',') + R.Cell(I, 'dst_name');
end;

procedure TDLT2a1ArgwriteSourceDriftGuardTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2a1argwrite');
  var Exe: string:= TDLPaths.EngineExe;
  if Exe = '' then
    raise EInvalidOpException.Create('engine exe not found (set DLTESTER_ENGINE_EXE)');
  // drift run: gated index, shorten uA.pas at the gate
  var Drift: string:= TPath.Combine(FWork, 'drift');
  NewFixture(Drift);
  var Gate: string:= TPath.Combine(FWork, 'gate');
  TDirectory.CreateDirectory(Gate);
  var Db: string:= TPath.Combine(Drift, 'fx.sqlite');
  var Res: TDLProcResult;
  var Env: string:= GetEnvironmentVariable(GATE_VAR);
  SetEnvironmentVariable(GATE_VAR, PChar(Gate));
  var Task: ITask:= TTask.Run(
    procedure
    begin
      Res:= TDLProcess.Run(Exe, ['index', Drift, '--db', Db], Drift, INDEX_TIMEOUT_MS);
    end);
  try
    var Mark: string:= TPath.Combine(Gate, 'argwrites.reached');
    var Sw: TStopwatch:= TStopwatch.StartNew;
    while not (TFile.Exists(Mark) or (Task.Status in [TTaskStatus.Completed, TTaskStatus.Exception, TTaskStatus.Canceled]) or
      (Sw.Elapsed.TotalSeconds >= GATE_WAIT_S)) do
      Sleep(POLL_MS);
    FReached:= TFile.Exists(Mark);
    if FReached then
      TT2a1.PutLines(TPath.Combine(Drift, 'uA.pas'), ['unit uA;', '', 'interface', '', 'type', '  TFoo = class', '  private', '    FValue: Integer;', '  public',
        '    function Get: Integer;', '  end;', '', 'implementation', '', 'function TFoo.Get: Integer;', 'begin', '  Result := 0;', 'end;', '', 'end.']);
    TFile.WriteAllText(TPath.Combine(Gate, 'argwrites.go'), 'go', TEncoding.ASCII);
    Task.Wait(INDEX_TIMEOUT_MS);
  finally
    SetEnvironmentVariable(GATE_VAR, (if Env = '' then nil else PChar(Env)));
  end;
  FDriftExit:= Res.ExitCode;
  FDriftErr:= Res.StdErr;
  FDriftRows:= (if TFile.Exists(Db) then FieldRows(Db) else '');
  // control: same fixture, no gate
  var Ctl: string:= TPath.Combine(FWork, 'control');
  NewFixture(Ctl);
  var CDb: string:= TPath.Combine(Ctl, 'fx.sqlite');
  var C: TDLProcResult:= TDLProcess.Run(Exe, ['index', Ctl, '--db', CDb], Ctl, INDEX_TIMEOUT_MS);
  FCtlExit:= C.ExitCode;
  FCtlRows:= (if TFile.Exists(CDb) then FieldRows(CDb) else '');
end;

procedure TDLT2a1ArgwriteSourceDriftGuardTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a1ArgwriteSourceDriftGuardTest.D1GateReached;
begin
  Assert.IsTrue(FReached, 'D1 the engine reached gate argwrites (seam present)');
end;

procedure TDLT2a1ArgwriteSourceDriftGuardTest.D2DriftDoesNotKillPass;
begin
  Assert.IsTrue((FDriftExit = 0) and not FDriftErr.Contains('Range check error'), 'D2 a source shortened at the gate does not kill the pass (exit 0, no Range check error); exit=' + IntToStr(FDriftExit) + '; ' + FDriftErr);
end;

procedure TDLT2a1ArgwriteSourceDriftGuardTest.D3UntouchedKeepsFieldRow;
begin
  Assert.IsTrue(FDriftRows.Contains('FCount'), 'D3 POSITIVE CONTROL: untouched uB keeps its field argout row (FCount); rows: ' + FDriftRows);
end;

procedure TDLT2a1ArgwriteSourceDriftGuardTest.D4ControlNoGate;
begin
  Assert.IsTrue((FCtlExit = 0) and FCtlRows.Contains('FCount'), 'D4 CONTROL (no gate): exit 0 and the same FCount row; exit=' + IntToStr(FCtlExit) + ' rows: ' + FCtlRows);
end;

initialization
  GLongRead:= '  Result :=' + StringOfChar(' ', 60) + 'FValue;';
  TDUnitX.RegisterTestFixture(TDLT2a1ArgwriteSourceDriftGuardTest);

end.
