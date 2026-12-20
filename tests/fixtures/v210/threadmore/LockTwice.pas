unit LockTwice;

interface

uses
  System.SysUtils, System.SyncObjs;

type
  TStock = class
  private
    FSpin: TSpinLock;
    FOther: TSpinLock;
    FRw: TLightweightMREW;
    FSection: TCriticalSection;
    FSync: TMREWSync;
    FCount: Integer;
    procedure Bump;
    procedure BumpIf(pDo: Boolean);
    procedure BumpHeld;
    procedure ReadOnly;
    procedure OwnLock;
  public
    procedure Nested;
    procedure Upgrade;
    procedure ThroughCall;
    procedure ReadThenWriteCall;
    procedure Fine;
    procedure Branches(pFast: Boolean);
    procedure Reentrant;
    procedure Later;
  end;

implementation

procedure TStock.Nested;
begin
  FSpin.Enter;
  try
    FSpin.Enter; // FIRE
    Inc(FCount);
  finally
    FSpin.Exit;
  end;
end;

procedure TStock.Upgrade;
begin
  FRw.BeginRead;
  try
    if FCount = 0 then
    begin
      FRw.BeginWrite; // FIRE
      FCount := 1;
      FRw.EndWrite;
    end;
  finally
    FRw.EndRead;
  end;
end;

procedure TStock.Bump;
begin
  FSpin.Enter;
  try
    Inc(FCount);
  finally
    FSpin.Exit;
  end;
end;

procedure TStock.BumpIf(pDo: Boolean);
begin
  if not pDo then Exit;
  FSpin.Enter;
  Inc(FCount);
  FSpin.Exit;
end;

procedure TStock.BumpHeld;
begin
  Inc(FCount);
end;

procedure TStock.ReadOnly;
begin
  FRw.BeginRead;
  FRw.EndRead;
end;

procedure TStock.OwnLock;
var
  FSpin: TSpinLock;
begin
  FSpin := TSpinLock.Create(False);
  FSpin.Enter;
  FSpin.Exit;
end;

procedure TStock.ThroughCall;
begin
  FSpin.Enter;
  try
    Bump; // FIRE
    Self.Bump(); // FIRE
    BumpIf(True);
    BumpHeld;
    OwnLock;
  finally
    FSpin.Exit;
  end;
  Bump;
end;

procedure TStock.ReadThenWriteCall;
begin
  FRw.BeginWrite;
  try
    ReadOnly; // FIRE
  finally
    FRw.EndWrite;
  end;
  FRw.BeginRead;
  try
    ReadOnly;
  finally
    FRw.EndRead;
  end;
end;

procedure TStock.Fine;
begin
  FSpin.Enter;
  FOther.Enter;
  FOther.Exit;
  FSpin.Exit;
  FSpin.Enter;
  FSpin.Exit;
  FRw.BeginRead;
  FRw.BeginRead;
  FRw.EndRead;
  FRw.EndRead;
  FSpin.Enter;
  if not FSpin.TryEnter then Inc(FCount);
  FSpin.Exit;
end;

procedure TStock.Branches(pFast: Boolean);
begin
  if pFast then
  begin
    FSpin.Enter;
  end
  else
    FSpin.Enter;
  Inc(FCount);
  FSpin.Exit;
end;

procedure TStock.Reentrant;
begin
  FSection.Enter;
  FSection.Enter;
  FSection.Leave;
  FSection.Leave;
  FSync.BeginRead;
  FSync.BeginWrite;
  FSync.EndWrite;
  FSync.EndRead;
end;

procedure TStock.Later;
begin
  FSpin.Enter;
  try
    TProc(
      procedure
      begin
        FSpin.Enter;
        FSpin.Exit;
      end);
  finally
    FSpin.Exit;
  end;
end;

end.
