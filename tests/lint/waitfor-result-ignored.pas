unit WaitForResultIgnored;

// Fixture for rule waitfor-result-ignored.
// Hits: Event.WaitFor(<timeout>) as a bare statement (the TWaitResult is the timeout report).
// Silent: result tested, INFINITE timeout, TThread.WaitFor without arguments.

interface

implementation

uses
  System.SyncObjs, System.Classes, Winapi.Windows;

procedure Run(Thr: TThread);
var
  Ev: TEvent;
  Sem: TSemaphore;
begin
  Ev.WaitFor(1000);
  Sem.WaitFor(50);
  if Ev.WaitFor(1000) = wrSignaled then Exit;
  Ev.WaitFor(INFINITE);
  Thr.WaitFor;
end;

end.