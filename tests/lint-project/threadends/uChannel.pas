unit uChannel;

{ Taken from DRagLint.Core.ControlChannel (2.14), shortened: the listener is let go when it does not end in time. }

interface

uses
  System.Classes;

type
  TListener = class(TThread)
  protected
    procedure Execute; override;
  end;

  TChannel = class
  strict private
    FListener: TListener;
  public
    procedure Listen;
    destructor Destroy; override;
  end;

implementation

uses
  Winapi.Windows, System.SysUtils, System.SyncObjs;

const
  WAKE_ATTEMPTS = 5;
  WAKE_POLL_MS = 100;
  LISTENER_JOIN_MS = 5000;

var
  GReplied: TEvent;

procedure TListener.Execute;
begin
  GReplied.SetEvent;
end;

procedure TChannel.Listen;
begin
  FListener:= TListener.Create(True); // HIT
  FListener.FreeOnTerminate:= False;
  FListener.Start;
end;

destructor TChannel.Destroy;
var
  I: Integer;
begin
  if FListener <> nil then
  begin
    FListener.Terminate;
    GReplied.WaitFor(WAKE_POLL_MS);
    for I:= 1 to WAKE_ATTEMPTS do
    begin
      if WaitForSingleObject(FListener.Handle, 0) = WAIT_OBJECT_0 then Break;
      if WaitForSingleObject(FListener.Handle, WAKE_POLL_MS) = WAIT_OBJECT_0 then Break;
    end;
    if WaitForSingleObject(FListener.Handle, LISTENER_JOIN_MS) = WAIT_OBJECT_0 then FreeAndNil(FListener)
    else
    begin
      FListener.FreeOnTerminate:= True;
      FListener:= nil;
    end;
  end;
  GReplied.Free; { the end of the event is no wait for the thread that sets it }
  inherited Destroy;
end;

end.
