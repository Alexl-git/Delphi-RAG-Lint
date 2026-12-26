---
rule: lock-empty-region
units: System.SyncObjs
scope: project
also: criticalsection-not-released
---

# lock-empty-region

The lock is released before the work starts, so the work is not protected.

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
  TMonitor.Enter(FLock);
  TMonitor.Exit(FLock);
  Inc(FCount);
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
  TMonitor.Enter(FLock);
  try
    Inc(FCount);
  finally
    TMonitor.Exit(FLock);
  end;
end;
```

## Delphi 5

TMonitor came with Delphi 2009. In older versions use a TCriticalSection of the unit SyncObjs.
