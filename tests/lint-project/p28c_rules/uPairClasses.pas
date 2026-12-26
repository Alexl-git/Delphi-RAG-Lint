unit uPairClasses;

interface

uses
  System.SyncObjs;

type
  TConnection = class
  public
    procedure StartTransaction;
    procedure Commit;
  end;

  TAdapter = class
  public
    constructor Create(pConnection: TConnection);
  end;

  TGroup = class
  private
    FItems: array[0..3] of TConnection;
  public
    procedure StartTransaction;
  end;

  TShared = class
  public
    Lock: TRTLCriticalSection;
  end;

procedure Callback(pWanted: Boolean; pLock: TCriticalSection);
function Open: TAdapter;
procedure Prepare(pShared: TShared);
procedure Probe(pLock: TCriticalSection);
procedure Writes(pLock: TCriticalSection);
procedure Forgets;

implementation

procedure TConnection.StartTransaction;
begin
  Writeln(1);
end;

procedure TConnection.Commit;
begin
  Writeln(2);
end;

constructor TAdapter.Create(pConnection: TConnection);
begin
  inherited Create;
end;

procedure TGroup.StartTransaction;
var
  Item: TConnection;
begin
  for Item in FItems do
    Item.StartTransaction;
end;

procedure Callback(pWanted: Boolean; pLock: TCriticalSection);
begin
  if pWanted then
    pLock.Acquire
  else
    pLock.Release;
end;

function Open: TAdapter;
var
  Connection: TConnection;
begin
  Connection := TConnection.Create;
  Connection.StartTransaction;
  Result := TAdapter.Create(Connection);
end;

procedure Prepare(pShared: TShared);
var
  Shared: TShared;
begin
  Shared := pShared;
  InitializeCriticalSection(Shared.Lock);
end;

procedure Probe(pLock: TCriticalSection);
begin
  pLock.Acquire;
  pLock.Release;
end;

procedure Writes(pLock: TCriticalSection);
begin
  pLock.Acquire; // HIT
  Writeln(3);
  pLock.Release;
end;

procedure Forgets;
var
  Connection: TConnection;
begin
  Connection := TConnection.Create;
  Connection.StartTransaction; // HIT
  Writeln(4);
end;

end.
