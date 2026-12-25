---
rule: inherited-without-ancestor
also: inherited-bare
---

# inherited-without-ancestor

No ancestor has this method, so inherited does nothing. The reader believes that base behaviour runs here.

## Wrong

```pascal
type
  TCounter = class
  protected
    FValue: Integer;
  public
    procedure Clear;
  end;

procedure TCounter.Clear;
begin
  inherited;
  FValue := 0;
end;
```

## Right

```pascal
type
  TCounter = class
  protected
    FValue: Integer;
  public
    procedure Clear;
  end;

procedure TCounter.Clear;
begin
  FValue := 0;
end;
```
