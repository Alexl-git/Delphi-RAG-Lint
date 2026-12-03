unit ThrCfg;

{ v165 RC-B fixture: thread-configured-after-start. A line marked FIRE must report, every other line stays silent. }

interface

uses
  System.Classes;

type
  TCfgWorker = class(TThread)
  public
    Data: Integer;
    Name: string;
  protected
    procedure Execute; override;
  end;

  TCfgChild = class(TCfgWorker);

  TCfgPlain = class
  public
    Data: Integer;
    procedure Start;
  end;

procedure BadData(D: Integer);
procedure BadFreeOnTerminate;
procedure BadDescendant;
procedure GoodSuspended(D: Integer);
procedure NearList;
procedure NearCall;
procedure NearPlain;
procedure NearReassign;
procedure NearCallThenConfig;

implementation

procedure TCfgWorker.Execute;
begin
  Data:= Data + 1;
end;

procedure TCfgPlain.Start;
begin
  Data:= 1;
end;

procedure BadData(D: Integer);
var
  W: TCfgWorker;
begin
  W:= TCfgWorker.Create(False);
  W.Data:= D; // FIRE thread-configured-after-start
  W.Name:= 'x'; // FIRE thread-configured-after-start
end;

procedure BadFreeOnTerminate;
var
  W: TCfgWorker;
begin
  W:= TCfgWorker.Create(False);
  W.FreeOnTerminate:= True; // FIRE thread-configured-after-start
end;

procedure BadDescendant;
var
  W: TCfgChild;
begin
  W:= TCfgChild.Create(False);
  if W <> nil then
    W.Data:= 2;
  W.Priority:= tpLower; // FIRE thread-configured-after-start
end;

procedure GoodSuspended(D: Integer);
var
  W: TCfgWorker;
begin
  W:= TCfgWorker.Create(True);
  W.Data:= D;
  W.FreeOnTerminate:= True;
  W.Start;
end;

procedure NearList;
var
  L: TStringList;
begin
  L:= TStringList.Create;
  L.Sorted:= True;
  L.Free;
end;

procedure NearCall;
var
  W: TCfgWorker;
begin
  W:= TCfgWorker.Create(False);
  W.WaitFor;
  W.Free;
end;

procedure NearPlain;
var
  P: TCfgPlain;
begin
  P:= TCfgPlain.Create;
  P.Data:= 3;
  P.Free;
end;

procedure NearReassign;
var
  W: TCfgWorker;
begin
  W:= TCfgWorker.Create(False);
  W:= TCfgWorker.Create(True);
  W.Data:= 4;
  W.Start;
end;

procedure NearCallThenConfig;
var
  W: TCfgWorker;
begin
  W:= TCfgWorker.Create(False);
  W.Terminate;
  W.Name:= 'w';
end;

end.
