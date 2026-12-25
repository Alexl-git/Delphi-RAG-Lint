---
rule: lock-record-copied
units: System.SyncObjs
scope: project
---

# lock-record-copied

A lock record passed by value is a copy. The original stays free, and two threads run the protected code together.

## Wrong

```pascal
type
  THits = class
  private
    FLock: TLightweightMREW;
    FCount: Integer;
  public
    constructor Create;
    procedure Reset;
    procedure Count;
  end;

procedure AddOne(ALock: TLightweightMREW; var ACount: Integer);
begin
  ALock.BeginWrite;
  try
    Inc(ACount);
  finally
    ALock.EndWrite;
  end;
end;

constructor THits.Create;
begin
  inherited Create;
  FLock := Default(TLightweightMREW);
end;

procedure THits.Reset;
begin
  FCount := 0;
end;

procedure THits.Count;
begin
  AddOne(FLock, FCount);
end;
```

## Right

```pascal
type
  THits = class
  private
    FLock: TLightweightMREW;
    FCount: Integer;
  public
    constructor Create;
    procedure Reset;
    procedure Count;
  end;

procedure AddOne(var ALock: TLightweightMREW; var ACount: Integer);
begin
  ALock.BeginWrite;
  try
    Inc(ACount);
  finally
    ALock.EndWrite;
  end;
end;

constructor THits.Create;
begin
  inherited Create;
  FLock := Default(TLightweightMREW);
end;

procedure THits.Reset;
begin
  FCount := 0;
end;

procedure THits.Count;
begin
  AddOne(FLock, FCount);
end;
```
