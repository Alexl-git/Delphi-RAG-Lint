unit TeardownProbe.Threads;

{ v1.62 SHUTDOWN-AV probe package unit. Mirrors the plugin's ghost-text stop:
  initialization starts a worker whose class lives in THIS package; it blocks
  on a named event the host owns. finalization (run by UnloadPackage, as the
  IDE does at exit) joins it with a short budget through JoinOrPin and, on
  timeout, abandons it. The host then unloads the package and releases the
  event: before the fix the worker wakes in an unmapped image and rtl's
  ThreadProc reads its VMT there -- the owner's rtl370 shutdown AV. }

interface

implementation

uses
    Winapi.Windows
  , System.Classes
  , System.SysUtils
  , DRagLint.Core.ThreadJoin
  ;

const
  /// Environment variable naming the host's gate event.
  GATE_ENV = 'DL_TEARDOWN_PROBE_GATE';
  /// The finalization join budget: far shorter than the host's gate delay.
  PROBE_JOIN_MS = 100;
  /// The worker never waits longer than this for the gate.
  GATE_WAIT_MS = 30000;

type
  TProbeThread = class(TThread)
    private
      FGate: THandle;
    protected
      procedure Execute; override;
    public
      constructor Create(AGate: THandle);
  end;

var
  GProbe: TProbeThread = nil;
  GGate : THandle = 0;

constructor TProbeThread.Create(AGate: THandle);
begin
  FGate:= AGate;
  inherited Create(False);
end;

procedure TProbeThread.Execute; // dl:ok exception-escapes-thread@454d -- test fixture thread: its body is one WaitForSingleObject, nothing to raise
begin
  WaitForSingleObject(FGate, GATE_WAIT_MS);
end;

initialization
  GGate:= OpenEvent(SYNCHRONIZE, False, PChar(GetEnvironmentVariable(GATE_ENV)));
  if GGate <> 0 then GProbe:= TProbeThread.Create(GGate);

finalization
  if JoinOrPin(GProbe, PROBE_JOIN_MS, 'probe') then GProbe.Free;
  GProbe:= nil;

end.
