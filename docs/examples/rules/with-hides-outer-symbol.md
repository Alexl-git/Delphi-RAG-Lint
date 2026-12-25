---
rule: with-hides-outer-symbol
scope: project
also: with-statement, param-name-prefix
---

# with-hides-outer-symbol

Inside the with block the name belongs to the target object, not to the parameter of the same name. The compiler does not warn.

## Wrong

```pascal
type
  TBox = class
    Width: Integer;
    Height: Integer;
  end;

procedure Resize(ABox: TBox; Width: Integer);
begin
  with ABox do
    Height := Width;
end;
```

## Right

```pascal
type
  TBox = class
    Width: Integer;
    Height: Integer;
  end;

procedure Resize(ABox: TBox; AWidth: Integer);
begin
  ABox.Height := AWidth;
end;
```
