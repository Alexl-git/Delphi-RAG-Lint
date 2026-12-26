---
rule: field-written-under-read-lock
units: System.SysUtils
scope: project
---

# field-written-under-read-lock

Many readers hold the read lock at the same time. Two of them count up together, and one of the two is lost. Who writes needs the write lock.

## Wrong

```pascal
type
  TPriceList = class
  strict private
    FLock: IReadWriteSync;
    FHits: Integer;
  public
    constructor Create;
    procedure CountHit;
    property Hits: Integer read FHits;
  end;

constructor TPriceList.Create;
begin
  inherited;
  FLock := TMultiReadExclusiveWriteSynchronizer.Create;
end;

procedure TPriceList.CountHit;
begin
  FLock.BeginRead;
  try
    Inc(FHits);
  finally
    FLock.EndRead;
  end;
end;
```

## Right

```pascal
type
  TPriceList = class
  strict private
    FLock: IReadWriteSync;
    FHits: Integer;
  public
    constructor Create;
    procedure CountHit;
    property Hits: Integer read FHits;
  end;

constructor TPriceList.Create;
begin
  inherited;
  FLock := TMultiReadExclusiveWriteSynchronizer.Create;
end;

procedure TPriceList.CountHit;
begin
  FLock.BeginWrite;
  try
    Inc(FHits);
  finally
    FLock.EndWrite;
  end;
end;
```

## Delphi 5

`strict private` came with Delphi 2005. In older versions write `private`.
