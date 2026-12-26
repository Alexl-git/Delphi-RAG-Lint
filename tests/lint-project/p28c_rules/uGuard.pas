unit uGuard;

interface

uses
  System.SyncObjs;

type
  TGuard = class(TInterfacedObject)
  private
    FLock: TCriticalSection;
  public
    constructor Create(pLock: TCriticalSection);
    destructor Destroy; override;
    procedure Work;
  end;

implementation

constructor TGuard.Create(pLock: TCriticalSection);
begin
  inherited Create;
  FLock := pLock;
  FLock.Enter;
end;

destructor TGuard.Destroy;
begin
  FLock.Leave;
  inherited;
end;

procedure TGuard.Work;
begin
  FLock.Enter; // HIT
  Writeln(1);
  FLock.Leave;
end;

end.
