unit uRestart;

{ thread-use-after-free-on-terminate: Start and Resume in the two branches of an IFDEF start the thread once (PREC28-B). }

interface

uses
  System.Classes;

procedure StartOnce(AThread: TThread);
procedure ReadLater(AThread: TThread);
procedure StopOne(AThread: TThread; AIsOwn: Boolean);
procedure StopLate(AThread: TThread; AIsOwn: Boolean);

implementation

procedure StartOnce(AThread: TThread);
begin
  AThread.FreeOnTerminate:= True;
  {$IFDEF UNICODE}
  AThread.Start;
  {$ELSE}
  AThread.Resume;
  {$ENDIF}
end;

procedure ReadLater(AThread: TThread);
begin
  AThread.FreeOnTerminate:= True;
  AThread.Start;
  AThread.Priority:= tpLower; // HIT
end;

procedure StopOne(AThread: TThread; AIsOwn: Boolean);
begin
  if AIsOwn then begin
    AThread.FreeOnTerminate:= True;
  end else begin
    AThread.Start;
    AThread.WaitFor;
  end;
end;

procedure StopLate(AThread: TThread; AIsOwn: Boolean);
begin
  if AIsOwn then begin
    AThread.FreeOnTerminate:= True;
  end;
  AThread.Start;
  AThread.WaitFor; // HIT
end;

end.
