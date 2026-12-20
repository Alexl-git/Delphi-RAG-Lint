unit Handlers;

{ Fixture of privileged-action-without-check: every FIRE line reports with the configuration of the test; nothing reports
  without it. }

interface

type
  RequiresRoleAttribute = class(TCustomAttribute)
  public
    constructor Create(const ARole: string);
  end;

  TStore = class
  public
    procedure DeleteAll;
    procedure PurgeOld;
    procedure ReadAll;
  end;

  IWorker = interface
    procedure WipeSafe;
    procedure WipeOpen;
  end;

  TWorker = class(TInterfacedObject, IWorker)
  private
    FStore: TStore;
  public
    procedure WipeSafe;
    procedure WipeOpen;
  end;

  TRunEvent = procedure of object;

  TCommands = class
  private
    FOnRun: TRunEvent;
    FWorker: IWorker;
    FStore: TStore;
    FIsAdmin: Boolean;
    procedure RequireAdmin;
    procedure Guarded;
    procedure Inner;
    procedure InnerOpen;
    procedure CallsItself(ADepth: Integer);
  public
    procedure cmdNoCheck;
    procedure cmdLateCheck;
    procedure cmdChecked;
    procedure cmdCheckedInHelper;
    procedure cmdOuterChecked;
    procedure cmdOuterOpen;
    procedure cmdOtherAction;
    [RequiresRole('admin')]
    procedure cmdAttribute;
    procedure cmdFlag;
    procedure cmdRecursive;
    procedure cmdPurge;
    procedure cmdBound;
    procedure cmdInterfaceSafe;
    procedure cmdInterfaceOpen;
    procedure Dispatch;
    procedure Bind;
    destructor Destroy; override;
  end;

implementation

constructor RequiresRoleAttribute.Create(const ARole: string);
begin
  inherited Create;
end;

procedure TStore.DeleteAll;
begin
end;

procedure CheckRole;
begin
end;

procedure TStore.PurgeOld;
begin
  CheckRole;
  DeleteAll; // NEAR-MISS the action checks for itself
end;

procedure TStore.ReadAll;
begin
end;

procedure TCommands.RequireAdmin;
begin
  if not FIsAdmin then Halt(1);
end;

procedure TCommands.Guarded;
begin
  RequireAdmin;
end;

procedure TCommands.cmdNoCheck;
begin
  FStore.DeleteAll; // FIRE privileged-action-without-check
end;

procedure TCommands.cmdLateCheck;
begin
  FStore.DeleteAll; // FIRE privileged-action-without-check
  RequireAdmin;
end;

procedure TCommands.cmdChecked;
begin
  RequireAdmin;
  FStore.DeleteAll; // NEAR-MISS checked first
end;

procedure TCommands.cmdCheckedInHelper;
begin
  Guarded;
  FStore.DeleteAll; // NEAR-MISS the helper checks
end;

procedure TCommands.Inner;
begin
  FStore.DeleteAll; // NEAR-MISS its only caller checks
end;

procedure TCommands.cmdOuterChecked;
begin
  RequireAdmin;
  Inner;
end;

procedure TCommands.InnerOpen;
begin
  FStore.DeleteAll; // FIRE privileged-action-without-check
end;

procedure TCommands.cmdOuterOpen;
begin
  InnerOpen;
end;

procedure TCommands.cmdOtherAction;
begin
  FStore.ReadAll; // NEAR-MISS not a privileged action
end;

procedure TCommands.cmdAttribute;
begin
  FStore.DeleteAll; // NEAR-MISS the attribute is the check
end;

procedure TCommands.cmdFlag;
begin
  if not FIsAdmin then Exit;
  FStore.DeleteAll; // NEAR-MISS the configured flag is read first
end;

procedure TCommands.CallsItself(ADepth: Integer);
begin
  FStore.DeleteAll; // NEAR-MISS reached only from itself and from a routine that checks
  if ADepth > 0 then CallsItself(ADepth - 1);
end;

procedure TCommands.cmdRecursive;
begin
  RequireAdmin;
  CallsItself(3);
end;

procedure TWorker.WipeSafe;
begin
  FStore.DeleteAll; // NEAR-MISS the caller over the interface checks
end;

procedure TWorker.WipeOpen;
begin
  FStore.DeleteAll; // FIRE privileged-action-without-check
end;

procedure TCommands.cmdInterfaceSafe;
begin
  RequireAdmin;
  FWorker.WipeSafe;
end;

procedure TCommands.cmdInterfaceOpen;
begin
  FWorker.WipeOpen;
end;

procedure TCommands.cmdBound;
begin
  FStore.DeleteAll; // NEAR-MISS the dispatcher checks
end;

procedure TCommands.Bind;
begin
  FOnRun := cmdBound;
end;

procedure TCommands.Dispatch;
begin
  RequireAdmin;
  FOnRun();
end;

destructor TCommands.Destroy;
begin
  FStore.DeleteAll; // NEAR-MISS a destructor is no command handler
  inherited Destroy;
end;

procedure TCommands.cmdPurge;
begin
  FStore.PurgeOld; // NEAR-MISS the action checks for itself
end;

end.