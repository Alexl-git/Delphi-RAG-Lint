---
rule: with-statement
---

# with-statement

In a with block a name can come from the target or from outside, and the reader cannot see which.

## Wrong

```pascal
type
  TBox = class
    Width: Integer;
    Height: Integer;
  end;

procedure Init(ABox: TBox);
begin
  with ABox do
  begin
    Width := 10;
    Height := 20;
  end;
end;
```

## Right

```pascal
type
  TBox = class
    Width: Integer;
    Height: Integer;
  end;

procedure Init(ABox: TBox);
begin
  ABox.Width := 10;
  ABox.Height := 20;
end;
```
