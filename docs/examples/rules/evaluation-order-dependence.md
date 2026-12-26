---
rule: evaluation-order-dependence
scope: project
---

# evaluation-order-dependence

Which side is calculated first? Delphi does not promise it. Another compiler version, or 64 bits instead of 32, and the result is a different one.

## Wrong

```pascal
type
  TCounter = class
  strict private
    FValue: Integer;
  public
    function Next: Integer;
  end;

function TCounter.Next: Integer;
begin
  Inc(FValue);
  Result := FValue;
end;

function Difference(ACounter: TCounter): Integer;
begin
  Result := ACounter.Next - ACounter.Next;
end;
```

## Right

```pascal
type
  TCounter = class
  strict private
    FValue: Integer;
  public
    function Next: Integer;
  end;

function TCounter.Next: Integer;
begin
  Inc(FValue);
  Result := FValue;
end;

function Difference(ACounter: TCounter): Integer;
var
  First, Second: Integer;
begin
  First := ACounter.Next;
  Second := ACounter.Next;
  Result := First - Second;
end;
```

## Delphi 5

`strict private` came with Delphi 2005. In older versions write `private`.
