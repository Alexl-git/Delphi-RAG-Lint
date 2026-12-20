unit LockNames;

interface

uses
  System.SysUtils, System.SyncObjs;

type
  { a state machine: Enter starts a state and has nothing to do with a lock }
  TStateMachine = class
  public
    procedure Enter;
    procedure Leave;
    procedure Acquire;
  end;

  { the name says monitor, the class is none }
  TSyncMonitorView = class(TStateMachine)
  end;

  TGate = class(TCriticalSection)
  end;

  TGateAlias = TCriticalSection;

  TRoom = class
  private
    FState: TStateMachine;
    FView: TSyncMonitorView;
    FLock: TCriticalSection;
    FGate: TGate;
    FAlias: TGateAlias;
    FSpin: TSpinLock;
    FMutex: TMutex;
    FOmni: TOmniCS;
    FCount: Integer;
  public
    procedure OwnEnter;
    procedure RealLocks;
    procedure Inlined;
    procedure Released;
    procedure Unknown;
  end;

implementation

procedure TStateMachine.Enter;
begin
end;

procedure TStateMachine.Leave;
begin
end;

procedure TStateMachine.Acquire;
begin
end;

procedure TRoom.OwnEnter;
var
  LState: TStateMachine;
begin
  LState := FState;
  LState.Enter;
  FState.Acquire;
  FView.Enter;
  Inc(FCount);
end;

procedure TRoom.RealLocks;
begin
  FLock.Enter; // FIRE
  FGate.Acquire; // FIRE
  FAlias.Enter; // FIRE
  FSpin.Enter; // FIRE
  FMutex.Acquire; // FIRE
  FOmni.Acquire; // FIRE
  Inc(FCount);
end;

procedure TRoom.Inlined;
begin
  var LLock := TCriticalSection.Create;
  LLock.Enter; // FIRE
  Inc(FCount);
  LLock.Free;
end;

procedure TRoom.Released;
begin
  FLock.Enter;
  try
    Inc(FCount);
  finally
    FLock.Leave;
  end;
end;

{ nothing tells what GlobalThing is }
procedure TRoom.Unknown;
begin
  GlobalThing.Enter;
  Inc(FCount);
end;

end.
