---
rule: inherited-bare
---

# inherited-bare

A bare inherited calls the method of the same name and signature, if there is one, and does nothing otherwise. After a rename in the base class it is silently empty.

## Wrong

```pascal
type
  TBase = class
  public
    procedure Reset;
  end;

  TDevice = class(TBase)
  protected
    FCount: Integer;
  public
    procedure Reset;
  end;

procedure TBase.Reset;
begin
  Writeln('reset');
end;

procedure TDevice.Reset;
begin
  inherited;
  FCount := 0;
end;
```

## Right

```pascal
type
  TBase = class
  public
    procedure Reset;
  end;

  TDevice = class(TBase)
  protected
    FCount: Integer;
  public
    procedure Reset;
  end;

procedure TBase.Reset;
begin
  Writeln('reset');
end;

procedure TDevice.Reset;
begin
  inherited Reset;
  FCount := 0;
end;
```
