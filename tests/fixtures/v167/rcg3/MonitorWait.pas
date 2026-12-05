unit MonitorWait;

interface

type
  TWaiter = class
  public
    procedure Bad;
    procedure BadCv;
    procedure Good;
    procedure Near;
  end;

implementation

uses
  System.SyncObjs;

var
  L: TObject;
  Ready: Boolean;

procedure TWaiter.Bad;
begin
  TMonitor.Enter(L);
  try
    if not Ready then
      TMonitor.Wait(L, 1000);  // FIRE monitor-wait-not-in-loop
  finally
    TMonitor.Exit(L);
  end;
end;

procedure TWaiter.BadCv;
var
  Cv: TConditionVariableCS;
  Cs: TCriticalSection;
begin
  if not Ready then
    Cv.WaitFor(Cs, 100);  // FIRE monitor-wait-not-in-loop
end;

procedure TWaiter.Good;
begin
  TMonitor.Enter(L);
  try
    while not Ready do
      TMonitor.Wait(L, INFINITE);
  finally
    TMonitor.Exit(L);
  end;
end;

procedure TWaiter.Near;
var
  FEvent: TEvent;
begin
  TMonitor.Enter(L);
  try
    repeat
      TMonitor.Wait(L, 100)
    until Ready;
  finally
    TMonitor.Exit(L);
  end;
  FEvent.WaitFor(100);
end;

end.
