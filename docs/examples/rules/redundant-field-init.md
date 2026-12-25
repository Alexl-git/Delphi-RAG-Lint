---
rule: redundant-field-init
---

# redundant-field-init

A new object starts with all fields zero, nil or empty. Setting them again is noise that hides the values that do matter.

## Wrong

```pascal
type
  TCounter = class
  private
    FCount: Integer;
    FStep: Integer;
  public
    constructor Create;
    function Next: Integer;
  end;

constructor TCounter.Create;
begin
  inherited Create;
  FCount := 0;
  FStep := 5;
end;

function TCounter.Next: Integer;
begin
  Inc(FCount, FStep);
  Result := FCount;
end;
```

## Right

```pascal
type
  TCounter = class
  private
    FCount: Integer;
    FStep: Integer;
  public
    constructor Create;
    function Next: Integer;
  end;

constructor TCounter.Create;
begin
  inherited Create;
  FStep := 5;
end;

function TCounter.Next: Integer;
begin
  Inc(FCount, FStep);
  Result := FCount;
end;
```
