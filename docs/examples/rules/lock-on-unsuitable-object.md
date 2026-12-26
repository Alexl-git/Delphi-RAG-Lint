---
rule: lock-on-unsuitable-object
scope: project
---

# lock-on-unsuitable-object

Each call creates its own list and locks that. No other thread ever waits, so the shared data is not protected at all.

## Wrong

```pascal
type
  TGuard = class
  end;

procedure Count(var AHits: Integer);
var
  Lock: TGuard;
begin
  Lock := TGuard.Create;
  try
    TMonitor.Enter(Lock);
    try
      Inc(AHits);
    finally
      TMonitor.Exit(Lock);
    end;
  finally
    Lock.Free;
  end;
end;
```

## Right

```pascal
type
  TGuard = class
  end;

  TCounter = class
  private
    FLock: TGuard;
    FHits: Integer;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Count;
  end;

constructor TCounter.Create;
begin
  inherited Create;
  FLock := TGuard.Create;
end;

destructor TCounter.Destroy;
begin
  FLock.Free;
  inherited;
end;

procedure TCounter.Count;
begin
  TMonitor.Enter(FLock);
  try
    Inc(FHits);
  finally
    TMonitor.Exit(FLock);
  end;
end;
```

## Delphi 5

TMonitor came with Delphi 2009. In older versions use a TCriticalSection of the unit SyncObjs.
