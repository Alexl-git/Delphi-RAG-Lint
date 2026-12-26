unit uHandOver;

{ thread-writes-global-unlocked: a write, then a signal, hands the value over when every reader waits for that signal first.
  A line with the mark HIT is reported, every other line is not. }

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  System.Classes,
  System.SyncObjs;

const
  WM_READY = WM_USER + 1;
  WM_OTHER = WM_USER + 2;

type
  TSender = class(TThread)
  private
    FDone: TEvent;
    procedure Deliver;
  protected
    procedure Execute; override;
  public
    function Answer: Integer;
  end;

  TReceiver = class
  public
    procedure WMReady(var pMessage: TMessage); message WM_READY;
    procedure WMOther(var pMessage: TMessage); message WM_OTHER;
    procedure Show;
  end;

var
  GShared: Integer;
  GSharedLate: Integer;
  GSharedEvent: TEvent;

implementation

var
  GEvent: TEvent;
  GOther: TEvent;
  GHandle: THandle;
  GWaited: Integer;
  GChecked: Integer;
  GLeft: Integer;
  GField: Integer;
  GKernel: Integer;
  GPosted: Integer;
  GQueued: Integer;
  GPolled: Integer;
  GWrongEvent: Integer;
  GTimeout: Integer;
  GBranch: Integer;
  GTooEarly: Integer;
  GAgain: Integer;
  GLoop: Integer;
  GWrongMessage: Integer;
  GNobody: Integer;
  GNoSignal: Integer;

procedure TSender.Deliver;
begin
  GWaited := 1;
  GChecked := 1;
  GLeft := 1;
  GPolled := 1; // HIT
  GWrongEvent := 1; // HIT
  GTimeout := 1; // HIT
  GBranch := 1; // HIT
  GTooEarly := 1; // HIT
  GAgain := 1; // HIT
  GNobody := 1; // HIT
  GWaited := GWaited * 2;
  if Assigned(GEvent) then GEvent.SetEvent;
  GAgain := 2; // HIT
end;

procedure TSender.Execute;
begin
  Deliver;
  GField := 1;
  FDone.SetEvent;
  GKernel := 1;
  SetEvent(GHandle);
  GPosted := 1;
  GWrongMessage := 1; // HIT
  PostMessage(0, WM_READY, 0, 0);
  GQueued := 1;
  TThread.Queue(nil, procedure begin Writeln(GQueued) end);
  while not Terminated do
  begin
    GLoop := GField; // HIT
    GEvent.SetEvent;
  end;
  GShared := 1;
  GSharedLate := 1; // HIT
  GSharedEvent.SetEvent;
  GNoSignal := 1; // HIT
end;

function TSender.Answer: Integer;
begin
  FDone.WaitFor(INFINITE);
  Result := GField;
end;

procedure TReceiver.WMReady(var pMessage: TMessage);
begin
  Writeln(GPosted);
end;

procedure TReceiver.WMOther(var pMessage: TMessage);
begin
  Writeln(GWrongMessage);
end;

procedure TReceiver.Show;
begin
  Writeln(GPolled, GNoSignal);
end;

procedure Waits;
begin
  GEvent.WaitFor;
  if GWaited > 0 then Writeln(GWaited, GLoop, GAgain);
end;

procedure Checks;
begin
  if GEvent.WaitFor(100) = wrSignaled then
    Writeln(GChecked);
  WaitForSingleObject(GHandle, INFINITE);
  Writeln(GKernel);
end;

procedure Leaves;
begin
  if GEvent.WaitFor(100) <> wrSignaled then Exit;
  Writeln(GLeft);
end;

procedure WaitsBadly(pNow: Boolean);
begin
  Writeln(GTooEarly);
  GEvent.WaitFor(100);
  Writeln(GTimeout);
  if pNow then GEvent.WaitFor(INFINITE) else Writeln(GBranch);
  GOther.WaitFor(INFINITE);
  Writeln(GWrongEvent);
end;

initialization
  Waits;
  Checks;
  Leaves;
  WaitsBadly(True);

end.
