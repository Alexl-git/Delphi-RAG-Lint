unit uGuard;

{ G4.3 fixture: routines that hand back a guard interface (the lock is held while the interface lives). }

interface

uses
  System.SyncObjs;

type
  IFoo = interface
    ['{8E0E4C22-6E36-4E0B-9C61-3E54B1E2A101}']
    procedure Ping;
  end;

  ILockScope = interface
    ['{8E0E4C22-6E36-4E0B-9C61-3E54B1E2A102}']
  end;

  TLockGuard = class(TInterfacedObject, ILockScope)
  private
    FCS: TCriticalSection;
  public
    constructor Create(ACS: TCriticalSection);
    destructor Destroy; override;
  end;

  TLocker = class
  private
    FCS: TCriticalSection;
  public
    function Lock: ILockScope;
    function Count: Integer;
    function Service: IFoo;
  end;

function AcquireLock(ACS: TCriticalSection): IInterface;
function GetService: IFoo;
function BeginBatch: ILockScope;

implementation

constructor TLockGuard.Create(ACS: TCriticalSection);
begin
  inherited Create;
  FCS := ACS;
  FCS.Enter;
end;

destructor TLockGuard.Destroy;
begin
  FCS.Leave;
  inherited Destroy;
end;

function TLocker.Lock: ILockScope;
begin
  Result := TLockGuard.Create(FCS);
end;

function TLocker.Count: Integer;
begin
  Result := 0;
end;

function TLocker.Service: IFoo;
begin
  Result := nil;
end;

function AcquireLock(ACS: TCriticalSection): IInterface;
begin
  Result := TLockGuard.Create(ACS);
end;

function GetService: IFoo;
begin
  Result := nil;
end;

var
  GBatchLock: TCriticalSection;

function BeginBatch: ILockScope;
begin
  Result := TLockGuard.Create(GBatchLock);
end;

end.
