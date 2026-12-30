unit DLT.V169cli168a.ListenerGone;

/// <summary>2.14: no listener of the control channel outlives the run. `document --apply --reindex` indexes inside its own
/// verb, so the dispatcher of `index` never closes the channel that this index run opened.</summary>
/// <remarks>Process route. The engine stops at the gate 'channels', which lies in the finalization of its channel unit; the
/// test looks there for a pipe whose status names the scratch database. Category v169cli168a.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The control pipe is gone before the engine's units are finalized.</summary>
  [TestFixture]
  [Category('v169cli168a')]
  TDLTV314ListenerGoneTest = class
  public
    /// <summary>The run opens the channel (its stderr says so), ends with 0, and at the gate no control pipe answers for
    /// its database any more.</summary>
    [Test] procedure DocumentReindexClosesItsChannel;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  System.Diagnostics,
  DRagLint.Core.ControlChannel,
  DLT.Process,
  DLT.Paths,
  DLT.WorkDir;

const
  GATE = 'channels';
  GATE_ENV = 'DRAGLINT_TEST_GATE_' + GATE;
  WARM_ENV = 'DRAGLINT_RULE_CACHE_WARM';
  CONNECT_MS = 500;
  POLL_MS = 25;
  WAIT_MS = 110000;
  SPAWN_TIMEOUT_MS = 120000;
  PROJECT = 'program App;'#13#10'uses'#13#10'  uApp in ''uApp.pas'';'#13#10'begin'#13#10'  AppDo(1);'#13#10'end.'#13#10;
  UNIT_TEXT = 'unit uApp;'#13#10'interface'#13#10'/// <summary>Does it.</summary>'#13#10'procedure AppDo(pX: Integer);'#13#10 +
    'implementation'#13#10'procedure AppDo(pX: Integer);'#13#10'begin'#13#10'  if pX > 1 then AppDo(pX - 1);'#13#10'end;'#13#10'end.'#13#10;

{ The control pipe whose status names the database, '' when none answers. }
function PipeOf(const pDb: string): string;
begin
  for var Pipe: string in ListControlPipesForThisUser do
  begin
    var Reply, Err: string;
    if ControlRequest(Pipe, CONTROL_MSG_STATUS, CONNECT_MS, Reply, Err) and ContainsText(Reply, pDb) then Exit(Pipe);
  end;
  Result:= '';
end;

procedure TDLTV314ListenerGoneTest.DocumentReindexClosesItsChannel;
begin
  Assert.IsTrue(TDLPaths.EngineExe <> '', 'engine exe not found (set DLTESTER_ENGINE_EXE)');
  var Work: string:= TDLWorkDir.New('listener-gone');
  try
    var Dpr: string:= TPath.Combine(Work, 'App.dpr');
    var Db: string:= TPath.Combine(Work, 'gone.sqlite');
    TFile.WriteAllText(Dpr, PROJECT, TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(Work, 'uApp.pas'), UNIT_TEXT, TEncoding.ASCII);
    var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['index', '--project', Dpr, '--db', Db], Work, SPAWN_TIMEOUT_MS);
    Assert.AreEqual(0, R.ExitCode, 'index: ' + R.Both);
    var Reached: Boolean:= False;
    var Left: string:= '';
    var Look: TThread:= TThread.CreateAnonymousThread(
      procedure
      begin
        try
          var T: TStopwatch:= TStopwatch.StartNew;
          while not Reached and (T.ElapsedMilliseconds < WAIT_MS) do
          begin
            Sleep(POLL_MS);
            Reached:= FileExists(TPath.Combine(Work, GATE + '.reached'));
          end;
          if Reached then Left:= PipeOf(Db);
        except
          on E: Exception do Left:= 'the look failed: ' + E.Message;
        end;
        TFile.WriteAllText(TPath.Combine(Work, GATE + '.go'), 'go');
      end);
    Look.FreeOnTerminate:= False;
    SetEnvironmentVariable(GATE_ENV, PChar(Work));
    SetEnvironmentVariable(WARM_ENV, 'off'); { a background engine of the run would stop at the gate too }
    try
      Look.Start;
      R:= TDLProcess.Run(TDLPaths.EngineExe, ['document', '--project', Dpr, '--apply', '--reindex', '--no-backup', '--db', Db], Work,
        SPAWN_TIMEOUT_MS);
      Look.WaitFor;
    finally
      SetEnvironmentVariable(GATE_ENV, nil);
      SetEnvironmentVariable(WARM_ENV, nil);
      Look.Free;
    end;
    Assert.AreEqual(0, R.ExitCode, 'document: ' + R.Both);
    Assert.Contains(R.Both, 'control channel listening', 'the run opened the channel');
    Assert.IsTrue(Reached, 'the engine came to the gate');
    Assert.AreEqual('', Left, 'a control pipe still answers for the database while the units are finalized');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV314ListenerGoneTest);

end.
