unit LockObject;

{ lock-on-unsuitable-object: every "// FIRE" line reports, nothing else does. }

interface

uses
  System.Classes, System.SyncObjs, Vcl.Forms;

type
  TFooClass = class of TFoo;

  TFoo = class
  private
    FName: string;
    FKind: TFooClass;
    FGate: TObject;
    FCount: Integer;
  public
    procedure OnString;
    procedure OnStringPointer;
    procedure OnClassName;
    procedure OnClassField;
    procedure OnClassType;
    procedure OnApplication;
    procedure OnScreen;
    procedure OnLocal;
    procedure OnLocalSection;
    procedure OnLocalSpin;
    procedure OnField;
    procedure OnSelf;
    procedure OnParam(pGate: TObject);
    procedure OnCast(pGate: Pointer);
    procedure OnSharedLocal;
    procedure OnLocalAlias;
    procedure OnLocalStored;
  end;

implementation

procedure TFoo.OnString;
begin
  TMonitor.Enter(TObject(FName)); // FIRE
  try
    Inc(FCount);
  finally
    TMonitor.Exit(TObject(FName));
  end;
end;

procedure TFoo.OnStringPointer;
begin
  System.TMonitor.Enter(Pointer(FName)); // FIRE
  Inc(FCount);
  System.TMonitor.Exit(Pointer(FName));
end;

procedure TFoo.OnClassName;
begin
  TMonitor.Enter(TObject(TFoo)); // FIRE
  Inc(FCount);
  TMonitor.Exit(TObject(TFoo));
end;

procedure TFoo.OnClassField;
begin
  TMonitor.Enter(TObject(FKind)); // FIRE
  Inc(FCount);
  TMonitor.Exit(TObject(FKind));
end;

procedure TFoo.OnClassType;
begin
  MonitorEnter(TObject(ClassType)); // FIRE
  Inc(FCount);
  MonitorExit(TObject(ClassType));
end;

procedure TFoo.OnApplication;
begin
  TMonitor.Enter(Application); // FIRE
  Inc(FCount);
  TMonitor.Exit(Application);
end;

procedure TFoo.OnScreen;
begin
  if TMonitor.TryEnter(Screen) then // FIRE
  begin
    Inc(FCount);
    TMonitor.Exit(Screen);
  end;
end;

procedure TFoo.OnLocal;
var
  Gate: TObject;
begin
  Gate := TObject.Create;
  try
    TMonitor.Enter(Gate); // FIRE
    Inc(FCount);
    TMonitor.Exit(Gate);
  finally
    Gate.Free;
  end;
end;

procedure TFoo.OnLocalSection;
begin
  var Section := TCriticalSection.Create;
  Section.Enter; // FIRE
  try
    Inc(FCount);
  finally
    Section.Leave;
    Section.Free;
  end;
end;

procedure TFoo.OnLocalSpin;
var
  Spin: TSpinLock;
begin
  Spin := TSpinLock.Create(False);
  Spin.Enter; // FIRE
  Inc(FCount);
  Spin.Exit;
end;

procedure TFoo.OnField;
begin
  TMonitor.Enter(FGate);
  Inc(FCount);
  TMonitor.Exit(FGate);
end;

procedure TFoo.OnSelf;
begin
  TMonitor.Enter(Self);
  Inc(FCount);
  TMonitor.Exit(Self);
end;

procedure TFoo.OnParam(pGate: TObject);
begin
  TMonitor.Enter(pGate);
  Inc(FCount);
  TMonitor.Exit(pGate);
end;

procedure TFoo.OnCast(pGate: Pointer);
begin
  TMonitor.Enter(TObject(pGate));
  Inc(FCount);
  TMonitor.Exit(TObject(pGate));
end;

{ the thread body uses the same local lock: it is shared through the capture }
procedure TFoo.OnSharedLocal;
var
  Section: TCriticalSection;
begin
  Section := TCriticalSection.Create;
  TThread.CreateAnonymousThread(
    procedure
    begin
      Section.Enter;
      Inc(FCount);
      Section.Leave;
    end).Start;
  Section.Enter;
  Inc(FCount);
  Section.Leave;
end;

procedure TFoo.OnLocalAlias;
var
  Gate: TObject;
begin
  Gate := FGate;
  TMonitor.Enter(Gate);
  Inc(FCount);
  TMonitor.Exit(Gate);
end;

procedure TFoo.OnLocalStored;
var
  Gate: TObject;
begin
  Gate := TObject.Create;
  FGate := Gate;
  TMonitor.Enter(Gate);
  Inc(FCount);
  TMonitor.Exit(Gate);
end;

end.
