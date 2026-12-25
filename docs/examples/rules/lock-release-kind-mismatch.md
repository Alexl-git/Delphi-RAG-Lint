---
rule: lock-release-kind-mismatch
units: System.SysUtils
scope: project
---

# lock-release-kind-mismatch

A read lock given back as a write lock leaves the lock in a wrong state. Later writers hang or get in while readers are still active.

## Wrong

```pascal
type
  THits = class
  private
    FLock: TMultiReadExclusiveWriteSynchronizer;
    FCount: Integer;
  public
    procedure Reset;
    constructor Create;
    destructor Destroy; override;
    function Read: Integer;
  end;

constructor THits.Create;
begin
  inherited Create;
  FLock := TMultiReadExclusiveWriteSynchronizer.Create;
end;

destructor THits.Destroy;
begin
  FLock.Free;
  inherited;
end;

procedure THits.Reset;
begin
  FCount := 0;
end;

function THits.Read: Integer;
begin
  FLock.BeginRead;
  try
    Result := FCount;
  finally
    FLock.EndWrite;
  end;
end;
```

## Right

```pascal
type
  THits = class
  private
    FLock: TMultiReadExclusiveWriteSynchronizer;
    FCount: Integer;
  public
    procedure Reset;
    constructor Create;
    destructor Destroy; override;
    function Read: Integer;
  end;

constructor THits.Create;
begin
  inherited Create;
  FLock := TMultiReadExclusiveWriteSynchronizer.Create;
end;

destructor THits.Destroy;
begin
  FLock.Free;
  inherited;
end;

procedure THits.Reset;
begin
  FCount := 0;
end;

function THits.Read: Integer;
begin
  FLock.BeginRead;
  try
    Result := FCount;
  finally
    FLock.EndRead;
  end;
end;
```
