unit uFot;
interface
uses System.Classes;
type
  TWorker = class(TThread)
  protected
    procedure Execute; override;
  end;
procedure RunElseBefore(AHigh: Boolean; var AMode: Integer);
procedure RunTwice;
procedure RunPlain;
procedure RunEither(AOwn: Boolean);
procedure RunElseThenStart(AOwn: Boolean);
procedure RunByKind(AKind: Integer);
procedure RunOneOf(AOld: Boolean);
implementation
procedure TWorker.Execute;
begin
end;
procedure RunElseBefore(AHigh: Boolean; var AMode: Integer);
var T: TWorker;
begin
  T := TWorker.Create(True);
  if AHigh then
  begin
    T.FreeOnTerminate := True;
  end;
  if AHigh then AMode := 1 else AMode := 2;
  T.Start;
  T.Priority := tpLower; // HIT thread-use-after-free-on-terminate
end;
procedure RunTwice;
var T: TWorker;
begin
  T := TWorker.Create(True);
  T.FreeOnTerminate := True;
  T.Start;
  T.Resume; // HIT thread-use-after-free-on-terminate
end;
procedure RunPlain;
var T: TWorker;
begin
  T := TWorker.Create(True);
  T.FreeOnTerminate := True;
  T.Start;
  T.Priority := tpLower; // HIT thread-use-after-free-on-terminate
end;
procedure RunEither(AOwn: Boolean);
var T: TWorker;
begin
  T := TWorker.Create(True);
  if AOwn then
    T.FreeOnTerminate := True
  else begin
    T.Start;
    T.Priority := tpLower; // OK thread-use-after-free-on-terminate
  end;
end;
procedure RunElseThenStart(AOwn: Boolean);
var T: TWorker;
begin
  T := TWorker.Create(True);
  if AOwn then
    T.FreeOnTerminate := True
  else
    T.Priority := tpHigher;
  T.Start;
  T.Priority := tpLower; // HIT thread-use-after-free-on-terminate
end;
procedure RunByKind(AKind: Integer);
var T: TWorker;
begin
  T := TWorker.Create(True);
  case AKind of
    1: T.FreeOnTerminate := True;
    2: AKind := 3;
  else
    T.Start;
    T.Priority := tpLower; // OK thread-use-after-free-on-terminate
  end;
end;
procedure RunOneOf(AOld: Boolean);
var T: TWorker;
begin
  T := TWorker.Create(True);
  T.FreeOnTerminate := True;
  {$IFDEF OLD}
  T.Resume;
  {$ENDIF}
  {$IFNDEF OLD}
  T.Start; // OK thread-use-after-free-on-terminate
  {$ENDIF}
end;
end.