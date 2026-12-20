unit ReadLockWrite;

interface

uses
  System.SysUtils, System.SyncObjs;

type
  TCache = class
  private
    FRw: TLightweightMREW;
    FSync: TMREWSync;
    FCount: Integer;
    FItems: TArray<string>;
    FHits: Integer;
  public
    function Get(pIndex: Integer): string;
    function Lookup(pIndex: Integer): string;
    procedure Put(const pValue: string);
    procedure Local;
    procedure Upgrade;
  end;

implementation

function TCache.Get(pIndex: Integer): string;
begin
  FRw.BeginRead;
  try
    Result := FItems[pIndex];
    FHits := FHits + 1; // FIRE
    Inc(FCount); // FIRE
    FItems[pIndex] := Result; // FIRE
  finally
    FRw.EndRead;
  end;
  FHits := 0;
end;

function TCache.Lookup(pIndex: Integer): string;
begin
  FSync.BeginRead;
  try
    Self.FCount := pIndex; // FIRE
    Result := FItems[pIndex];
  finally
    FSync.EndRead;
  end;
end;

procedure TCache.Put(const pValue: string);
begin
  FRw.BeginWrite;
  try
    FItems := FItems + [pValue];
    Inc(FCount);
  finally
    FRw.EndWrite;
  end;
end;

procedure TCache.Local;
var
  LCount: Integer;
begin
  FRw.BeginRead;
  try
    LCount := FCount;
    Inc(LCount);
  finally
    FRw.EndRead;
  end;
end;

procedure TCache.Upgrade;
begin
  FSync.BeginRead;
  try
    FSync.BeginWrite;
    try
      FCount := 0;
    finally
      FSync.EndWrite;
    end;
  finally
    FSync.EndRead;
  end;
end;

end.
