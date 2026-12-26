unit uDeepWrites;

{ thread-writes-global-unlocked: a line with the mark HIT is reported, every other line is not. Each global belongs to one way
  a thread reaches the write. }

interface

uses
  System.Classes,
  System.SyncObjs;

type
  TPump = class(TThread)
  private
    procedure First;
    procedure Second;
    procedure Third;
    procedure Guarded;
    procedure OnlyNamed;
    function Ready: Boolean;
    function Waiting: Boolean;
    function Handler: Integer;
  protected
    procedure Execute; override;
  end;

  TBasePump = class(TThread)
  protected
    GHidden: Integer;
    procedure Execute; override;
    procedure Step; virtual;
    procedure Finish; virtual;
    procedure Shared;
  end;

  TChildPump = class(TBasePump)
  protected
    procedure Step; override;
    procedure Finish; override;
  end;

  TOtherPump = class(TBasePump)
  protected
    procedure Execute; override;
    procedure Finish; override;
  end;

  TWork = class
  public
    procedure Run;
    procedure Twice;
    procedure Twice(pCount: Integer); overload;
    procedure Virt; virtual;
    class procedure Clean;
  end;

  TIdle = class
  public
    procedure Execute;
  end;

  TGetValue = function: Integer of object;

implementation

var
  GThird: Integer;
  GGuarded: Integer;
  GNamed: Integer;
  GReady: Integer;
  GWaiting: Integer;
  GHandler: Integer;
  GNested: Integer;
  GOwn: Integer;
  GStep: Integer;
  GFinish: Integer;
  GOtherFinish: Integer;
  GShared: Integer;
  GHidden: Integer;
  GRun: Integer;
  GTwice: Integer;
  GVirt: Integer;
  GClean: Integer;
  GIdle: Integer;
  GLock: TCriticalSection;

procedure Report(pMethod: TThreadMethod);
begin
  if Assigned(pMethod) then
    Writeln('named');
end;

procedure TPump.Third;
begin
  GThird := 1; // HIT
end;

procedure TPump.Second;
begin
  if not Terminated then
    Self.Third;
end;

procedure TPump.First;
begin
  while not Terminated do
    Second;
end;

procedure TPump.Guarded;
begin
  GGuarded := 1;
end;

procedure TPump.OnlyNamed;
begin
  GNamed := 1;
end;

function TPump.Ready: Boolean;
begin
  GReady := 1; // HIT
  Result := True;
end;

function TPump.Waiting: Boolean;
begin
  GWaiting := 1; // HIT
  Result := False;
end;

function TPump.Handler: Integer;
begin
  GHandler := 1;
  Result := 0;
end;

procedure TPump.Execute;
var
  Work: TWork;
  IsWaiting: Boolean;
  Get: TGetValue;

  procedure Inner;
  begin
    GNested := 1; // HIT
    First;
  end;

  procedure Consume;
  var
    GOwn: Integer;
  begin
    GOwn := 1;
    Writeln(GOwn);
  end;

begin
  Inner;
  Consume;
  if not Ready then
    Exit;
  IsWaiting := Waiting;
  Get := Handler;
  if IsWaiting and Assigned(Get) then
    Report(OnlyNamed);
  GLock.Enter;
  try
    Guarded;
  finally
    GLock.Leave;
  end;
  Work := TWork.Create;
  try
    Work.Run;
    Work.Twice;
    Work.Virt;
  finally
    Work.Free;
  end;
  TWork.Clean;
end;

procedure TBasePump.Execute;
begin
  Step;
  Finish;
end;

procedure TBasePump.Step;
begin
  Shared;
end;

procedure TBasePump.Finish;
begin
  GFinish := 1; // HIT
end;

procedure TBasePump.Shared;
begin
  GShared := 1; // HIT
  GHidden := 1;
end;

procedure TChildPump.Step;
begin
  inherited Step;
  GStep := 1; // HIT
end;

procedure TChildPump.Finish;
begin
  inherited;
end;

procedure TOtherPump.Execute;
begin
  Writeln('other');
end;

procedure TOtherPump.Finish;
begin
  GOtherFinish := 1;
end;

procedure TWork.Run;
begin
  GRun := 1; // HIT
end;

procedure TWork.Twice;
begin
  GTwice := 1;
end;

procedure TWork.Twice(pCount: Integer);
begin
  GTwice := pCount;
end;

procedure TWork.Virt;
begin
  GVirt := 1;
end;

class procedure TWork.Clean;
begin
  GClean := 1; // HIT
end;

procedure TIdle.Execute;
begin
  GIdle := 1;
end;

procedure Consume;
begin
  GOwn := 1;
end;

initialization
  GLock := TCriticalSection.Create;
  Consume;

finalization
  Writeln(GThird, GGuarded, GNamed, GReady, GWaiting, GHandler, GNested, GOwn, GStep, GFinish, GOtherFinish, GShared, GHidden, GRun, GTwice, GVirt, GClean, GIdle);
  GLock.Free;

end.
