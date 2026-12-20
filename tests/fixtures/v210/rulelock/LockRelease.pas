unit LockRelease;

{ lock-release-kind-mismatch: every "// FIRE" line reports, nothing else does. }

interface

uses
  System.SysUtils, System.SyncObjs;

type
  TSyncAlias = class(TMultiReadExclusiveWriteSynchronizer)
  end;

  TCache = class
  private
    FSync: TMultiReadExclusiveWriteSynchronizer;
    FShort: TMREWSync;
    FIntf: IReadWriteSync;
    FLight: TLightweightMREW;
    FOwn: TSyncAlias;
    FOther: TLightweightMREW;
    FCount: Integer;
  public
    function ReadWrong: Integer;
    procedure WriteWrong;
    function ReadWrongShort: Integer;
    function ReadWrongIntf: Integer;
    function ReadWrongLight: Integer;
    function ReadWrongOwn: Integer;
    procedure BothOpenedPairWrong;
    procedure InTask;
    function ReadRight: Integer;
    procedure WriteRight;
    procedure Upgrade;
    procedure Branches(pWrite: Boolean);
    procedure TwoLocks;
    procedure Downgrade;
    procedure LeaveForCaller;
    procedure TryWrite;
  end;

implementation

uses
  System.Threading;

function TCache.ReadWrong: Integer;
begin
  FSync.BeginRead;
  try
    Result := FCount;
  finally
    FSync.EndWrite; // FIRE
  end;
end;

procedure TCache.WriteWrong;
begin
  FSync.BeginWrite;
  try
    Inc(FCount);
  finally
    Self.FSync.EndRead; // FIRE
  end;
end;

function TCache.ReadWrongShort: Integer;
begin
  FShort.BeginRead;
  Result := FCount;
  FShort.EndWrite; // FIRE
end;

function TCache.ReadWrongIntf: Integer;
begin
  FIntf.BeginRead;
  Result := FCount;
  FIntf.EndWrite; // FIRE
end;

function TCache.ReadWrongLight: Integer;
begin
  FLight.BeginRead;
  try
    Result := FCount;
  finally
    FLight.EndWrite(); // FIRE
  end;
end;

function TCache.ReadWrongOwn: Integer;
begin
  FOwn.BeginRead;
  Result := FCount;
  FOwn.EndWrite; // FIRE
end;

procedure TCache.BothOpenedPairWrong;
begin
  FLight.BeginRead;
  try
    if FCount > 0 then Exit;
  finally
    FLight.EndRead;
  end;
  FLight.BeginWrite;
  try
    Inc(FCount);
  finally
    FLight.EndRead; // FIRE
  end;
end;

procedure TCache.InTask;
begin
  FLight.BeginWrite;
  try
    TTask.Run(
      procedure
      begin
        FOther.BeginRead;
        Inc(FCount);
        FOther.EndWrite; // FIRE
      end);
  finally
    FLight.EndWrite;
  end;
end;

function TCache.ReadRight: Integer;
begin
  FSync.BeginRead;
  try
    Result := FCount;
  finally
    FSync.EndRead;
  end;
end;

procedure TCache.WriteRight;
begin
  FLight.BeginWrite;
  try
    Inc(FCount);
  finally
    FLight.EndWrite;
  end;
end;

procedure TCache.Upgrade;
begin
  FSync.BeginRead;
  try
    if FCount = 0 then
    begin
      FSync.BeginWrite;
      try
        FCount := 1;
      finally
        FSync.EndWrite;
      end;
    end;
  finally
    FSync.EndRead;
  end;
end;

{ which release runs depends on the same condition as the acquire }
procedure TCache.Branches(pWrite: Boolean);
begin
  if pWrite then FSync.BeginWrite else FSync.BeginRead;
  try
    Inc(FCount);
  finally
    if pWrite then FSync.EndWrite else FSync.EndRead;
  end;
end;

procedure TCache.TwoLocks;
begin
  FLight.BeginRead;
  FOther.BeginWrite;
  Inc(FCount);
  FOther.EndWrite;
  FLight.EndRead;
end;

{ the caller holds the write lock: take the read lock, then give the write lock back }
procedure TCache.Downgrade;
begin
  FSync.BeginRead;
  FSync.EndWrite;
end;

procedure TCache.LeaveForCaller;
begin
  Inc(FCount);
  FSync.EndWrite;
end;

procedure TCache.TryWrite;
begin
  if FLight.TryBeginWrite then
  begin
    Inc(FCount);
    FLight.EndWrite;
  end
  else
  begin
    FLight.BeginRead;
    Inc(FCount);
    FLight.EndRead;
  end;
end;

end.
