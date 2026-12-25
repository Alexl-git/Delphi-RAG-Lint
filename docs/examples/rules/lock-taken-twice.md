---
rule: lock-taken-twice
units: System.SyncObjs
scope: project
---

# lock-taken-twice

The lock is not re-entrant. The second request waits until the first is released, by the very thread that is waiting.

## Wrong

```pascal
type
  TTally = class
  private
    FLock: TLightweightMREW;
    FCount: Integer;
  public
    constructor Create;
    procedure Reset;
    procedure Add;
    procedure AddTwo;
  end;

constructor TTally.Create;
begin
  inherited Create;
  FLock := Default(TLightweightMREW);
end;

procedure TTally.Reset;
begin
  FCount := 0;
end;

procedure TTally.Add;
begin
  FLock.BeginWrite;
  try
    Inc(FCount);
  finally
    FLock.EndWrite;
  end;
end;

procedure TTally.AddTwo;
begin
  FLock.BeginWrite;
  try
    Add;
    Add;
  finally
    FLock.EndWrite;
  end;
end;
```

## Right

```pascal
type
  TTally = class
  private
    FLock: TLightweightMREW;
    FCount: Integer;
  public
    constructor Create;
    procedure Reset;
    procedure Add;
    procedure AddTwo;
  end;

constructor TTally.Create;
begin
  inherited Create;
  FLock := Default(TLightweightMREW);
end;

procedure TTally.Reset;
begin
  FCount := 0;
end;

procedure TTally.Add;
begin
  FLock.BeginWrite;
  try
    Inc(FCount);
  finally
    FLock.EndWrite;
  end;
end;

procedure TTally.AddTwo;
begin
  FLock.BeginWrite;
  try
    Inc(FCount, 2);
  finally
    FLock.EndWrite;
  end;
end;
```
