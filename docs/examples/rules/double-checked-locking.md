---
rule: double-checked-locking
units: System.SysUtils, System.Classes, System.SyncObjs
---

# double-checked-locking

The first test reads the field without the lock. Another thread can see the pointer before the object behind it is ready. Always take the lock; it costs almost nothing.

## Wrong

```pascal
type
  TCache = class
  strict private
    FLock: TCriticalSection;
    FNames: TStringList;
  public
    constructor Create;
    destructor Destroy; override;
    function Names: TStringList;
  end;

constructor TCache.Create;
begin
  inherited;
  FLock := TCriticalSection.Create;
end;

destructor TCache.Destroy;
begin
  FNames.Free;
  FLock.Free;
  inherited;
end;

function TCache.Names: TStringList;
begin
  if FNames = nil then
  begin
    FLock.Enter;
    try
      if FNames = nil then
        FNames := TStringList.Create;
    finally
      FLock.Leave;
    end;
  end;
  Result := FNames;
end;
```

## Right

```pascal
type
  TCache = class
  strict private
    FLock: TCriticalSection;
    FNames: TStringList;
  public
    constructor Create;
    destructor Destroy; override;
    function Names: TStringList;
  end;

constructor TCache.Create;
begin
  inherited;
  FLock := TCriticalSection.Create;
end;

destructor TCache.Destroy;
begin
  FNames.Free;
  FLock.Free;
  inherited;
end;

function TCache.Names: TStringList;
begin
  FLock.Enter;
  try
    if FNames = nil then
      FNames := TStringList.Create;
    Result := FNames;
  finally
    FLock.Leave;
  end;
end;
```

## Delphi 5

`strict private` came with Delphi 2005. In older versions write `private`.
