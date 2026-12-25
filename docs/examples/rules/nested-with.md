---
rule: nested-with
also: with-statement
---

# nested-with

Two with blocks make it impossible to see which object a name belongs to. A new property in either class silently changes the meaning.

## Wrong

```pascal
type
  TSize = class
  public
    Width: Integer;
  end;
  TBox = class
  public
    Size: TSize;
    Count: Integer;
  end;

procedure Reset(ABox: TBox);
begin
  with ABox do
    with Size do
    begin
      Width := 0;
      Count := 0;
    end;
end;
```

## Right

```pascal
type
  TSize = class
  public
    Width: Integer;
  end;
  TBox = class
  public
    Size: TSize;
    Count: Integer;
  end;

procedure Reset(ABox: TBox);
begin
  ABox.Size.Width := 0;
  ABox.Count := 0;
end;
```
