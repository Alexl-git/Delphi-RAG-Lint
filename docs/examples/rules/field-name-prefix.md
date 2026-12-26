---
rule: field-name-prefix
---

# field-name-prefix

In a method a reader sees at the F that a value belongs to the object and lives on. Without it he takes Count for a local variable.

## Wrong

```pascal
type
  TCounter = class
  strict private
    Count: Integer;
  public
    procedure Step;
    property Value: Integer read Count;
  end;

procedure TCounter.Step;
begin
  Inc(Count);
end;
```

## Right

```pascal
type
  TCounter = class
  strict private
    FCount: Integer;
  public
    procedure Step;
    property Value: Integer read FCount;
  end;

procedure TCounter.Step;
begin
  Inc(FCount);
end;
```

## Delphi 5

`strict private` came with Delphi 2005. In older versions write `private`.
