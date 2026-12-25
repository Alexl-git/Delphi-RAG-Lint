---
rule: is-always-true
scope: project
---

# is-always-true

Every circle is a shape, so the test only asks whether the reference is nil. Probably another class was meant.

## Wrong

```pascal
type
  TShape = class
  end;
  TCircle = class(TShape)
  end;

function IsShape(ACircle: TCircle): Boolean;
begin
  Result := ACircle is TShape;
end;
```

## Right

```pascal
type
  TShape = class
  end;
  TCircle = class(TShape)
  end;

function IsShape(ACircle: TCircle): Boolean;
begin
  Result := Assigned(ACircle);
end;
```
