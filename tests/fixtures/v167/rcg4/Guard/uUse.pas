unit uUse;

{ G4.3 fixture: a guard interface dropped in statement position is released at once -- the lock is not held. }

interface

uses
  System.SyncObjs, uGuard;

type
  TUser = class
  private
    FCS: TCriticalSection;
    FLocker: TLocker;
  public
    procedure Work;
  end;

implementation

procedure TUser.Work;
var
  Guard: IInterface;
  Scope: ILockScope;
begin
  AcquireLock(FCS); // FIRE
  FLocker.Lock; // FIRE
  BeginBatch; // FIRE
  Guard := AcquireLock(FCS);
  Scope := FLocker.Lock;
  GetService;
  FLocker.Service;
  FLocker.Count;
  TLockGuard.Create(FCS);
  if (Guard <> nil) and (Scope <> nil) then
    Writeln('held');
end;

end.
