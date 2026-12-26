---
rule: unused-guard-interface
scope: project
---

# unused-guard-interface

The guard is released at the end of the statement that creates it, so nothing is protected afterwards.

## Wrong

```pascal
type
  IGuard = interface
    ['{2B7E5A10-6C2D-4E8F-A913-0D5C7B2E9F41}']
  end;

  TGuard = class(TInterfacedObject, IGuard)
  end;

  TCache = class
  private
    FCount: Integer;
  public
    function Lock: IGuard;
    procedure Clear;
    property Count: Integer read FCount;
  end;

function TCache.Lock: IGuard;
begin
  Result := TGuard.Create;
end;

procedure TCache.Clear;
begin
  Lock;
  FCount := 0;
end;
```

## Right

```pascal
type
  IGuard = interface
    ['{2B7E5A10-6C2D-4E8F-A913-0D5C7B2E9F41}']
  end;

  TGuard = class(TInterfacedObject, IGuard)
  end;

  TCache = class
  private
    FCount: Integer;
    FHeld: IGuard;
  public
    function Lock: IGuard;
    procedure Clear;
    property Count: Integer read FCount;
  end;

function TCache.Lock: IGuard;
begin
  Result := TGuard.Create;
end;

procedure TCache.Clear;
begin
  FHeld := Lock;
  try
    FCount := 0;
  finally
    FHeld := nil;
  end;
end;
```
