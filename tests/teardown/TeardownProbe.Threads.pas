unit TeardownProbe.Threads;

{ v1.62 SHUTDOWN-AV probe package unit. Mirrors the plugin's ghost-text stop:
  initialization starts a worker whose class lives in THIS package; it blocks
  on a named event the host owns. finalization (run by UnloadPackage, as the
  IDE does at exit) joins it with a short budget through JoinOrPin and, on
  timeout, abandons it. The host then unloads the package and releases the
  event: before the fix the worker wakes in an unmapped image and rtl's
  ThreadProc reads its VMT there -- the owner's rtl370 shutdown AV.

  v1.63 SHUT2 (H2): in mode 'queue' initialization instead queues a closure
  (code and interface VMT in THIS package) on the main thread, as the plugin's
  ~30 Queue / ForceQueue sites do; finalization stops the owned queue as the
  plugin's Editor finalization does. Before the fix the host's CheckSynchronize
  after the unload calls into the unmapped image.

  v1.66 IDE-AV: in mode 'anon' initialization starts an ANONYMOUS worker
  (CreateOwnedAnonymousThread, as the plugin's 16 fire-and-forget sites do)
  whose closure blocks on the gate; finalization calls StopOwnedThreads as the
  plugin's Editor finalization does. Before the fix the closure wakes in the
  unmapped image after the unload. }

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
  /// Environment variable naming the scenario (see TeardownHost.dpr).
  MODE_ENV = 'DL_TEARDOWN_PROBE_MODE';
  /// The H2 scenario: queue a closure instead of starting a worker.
  MODE_QUEUE = 'queue';
  /// The v1.66 IDE-AV scenario: an anonymous worker instead of a TThread subclass.
  MODE_ANON = 'anon';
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
  GQueuedRan: Boolean = False;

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
  if GetEnvironmentVariable(MODE_ENV) = MODE_QUEUE then
    ForceQueueOwned(procedure begin GQueuedRan:= True; end)
  else if (GetEnvironmentVariable(MODE_ENV) = MODE_ANON) and (GGate <> 0) then
    CreateOwnedAnonymousThread(procedure begin WaitForSingleObject(GGate, GATE_WAIT_MS); end).Start
  else if GGate <> 0 then
    GProbe:= TProbeThread.Create(GGate);

finalization
  StopOwnedThreads(PROBE_JOIN_MS);
  StopOwnedQueue;
  if JoinOrPin(GProbe, PROBE_JOIN_MS, 'probe') then GProbe.Free;
  GProbe:= nil;

end.
