---
rule: unused-private-member
scope: project
---

# unused-private-member

A private member that nothing uses cannot be used from outside either. It is dead code.

## Wrong

```pascal
type
  TCounter = class
  private
    FCount: Integer;
    FLegacy: Integer;
  public
    procedure Add;
    property Count: Integer read FCount;
  end;

procedure TCounter.Add;
begin
  Inc(FCount);
end;
```

## Right

```pascal
type
  TCounter = class
  private
    FCount: Integer;
  public
    procedure Add;
    property Count: Integer read FCount;
  end;

procedure TCounter.Add;
begin
  Inc(FCount);
end;
```
