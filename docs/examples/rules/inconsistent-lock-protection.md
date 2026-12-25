---
rule: inconsistent-lock-protection
units: System.SyncObjs
scope: project
---

# inconsistent-lock-protection

The field is protected in one method only. The other writes it while a thread is inside the lock.

## Wrong

```pascal
type
  THits = class
  private
    FLock: TCriticalSection;
    FCount: Integer;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Add;
    procedure Reset;
  end;

constructor THits.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
end;

destructor THits.Destroy;
begin
  FLock.Free;
  inherited;
end;

procedure THits.Add;
begin
  FLock.Enter;
  try
    Inc(FCount);
  finally
    FLock.Leave;
  end;
end;

procedure THits.Reset;
begin
  FCount := 0;
end;
```

## Right

```pascal
type
  THits = class
  private
    FLock: TCriticalSection;
    FCount: Integer;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Add;
    procedure Reset;
  end;

constructor THits.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
end;

destructor THits.Destroy;
begin
  FLock.Free;
  inherited;
end;

procedure THits.Add;
begin
  FLock.Enter;
  try
    Inc(FCount);
  finally
    FLock.Leave;
  end;
end;

procedure THits.Reset;
begin
  FLock.Enter;
  try
    FCount := 0;
  finally
    FLock.Leave;
  end;
end;
```
