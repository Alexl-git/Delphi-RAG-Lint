---
rule: with-multiple-items
also: with-statement
---

# with-multiple-items

With two targets nobody can tell which object a name belongs to, and a new field in one class silently changes the meaning.

## Wrong

```pascal
type
  TSize = class
    Width: Integer;
  end;

  TColor = class
    Value: Integer;
  end;

procedure Init(ASize: TSize; AColor: TColor);
begin
  with ASize, AColor do
  begin
    Width := 10;
    Value := 1;
  end;
end;
```

## Right

```pascal
type
  TSize = class
    Width: Integer;
  end;

  TColor = class
    Value: Integer;
  end;

procedure Init(ASize: TSize; AColor: TColor);
begin
  ASize.Width := 10;
  AColor.Value := 1;
end;
```
