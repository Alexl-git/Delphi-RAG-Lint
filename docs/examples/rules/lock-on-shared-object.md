---
rule: lock-on-shared-object
---

# lock-on-shared-object

Anyone who holds the instance can lock it too. Code outside the class can then block or deadlock this method.

## Wrong

```pascal
type
  THits = class
  private
    FCount: Integer;
  public
    procedure Add;
  end;

procedure THits.Add;
begin
  TMonitor.Enter(Self);
  try
    Inc(FCount);
  finally
    TMonitor.Exit(Self);
  end;
end;
```

## Right

```pascal
type
  THits = class
  private
    FCount: Integer;
    FLock: TObject;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Add;
  end;

constructor THits.Create;
begin
  inherited Create;
  FLock := TObject.Create;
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
