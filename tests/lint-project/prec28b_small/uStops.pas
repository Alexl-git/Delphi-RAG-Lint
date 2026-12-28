unit uStops;

{ thread-loop-without-terminated: the condition calls a routine that tests Terminated (PREC28-B). }

interface

uses
  System.Classes, System.SyncObjs;

type
  TTicker = class(TThread)
  private
    FPaused: Boolean;
  protected
    procedure Execute; override;
  end;

  TPoller = class(TThread)
  private
    FPaused: Boolean;
    function Idle: Boolean;
  protected
    procedure Execute; override;
  end;

  { 2.11: an event stops the thread }
  TClock = class(TThread)
  private
    FStop: TEvent;
    FCount: Integer;
  protected
    procedure Execute; override;
  end;

  TBlindClock = class(TThread)
  private
    FStop: TEvent;
    FCount: Integer;
  protected
    procedure Execute; override;
  end;

implementation

procedure TTicker.Execute;

  function Closed: Boolean;
  begin
    Result := Terminated or FPaused;
  end;

begin
  while not Closed do
    Sleep(10);
end;

function TPoller.Idle: Boolean;
begin
  Result := FPaused;
end;

procedure TPoller.Execute;
begin
  while not Idle do // HIT
    Sleep(10);
end;

procedure TClock.Execute;
begin
  while FStop.WaitFor(10) = wrTimeout do
    Inc(FCount);
end;

procedure TBlindClock.Execute;
begin
  while FCount < MaxInt do // HIT
    FStop.WaitFor(10);
end;

end.
