---
rule: missing-doc
scope: project
---

# missing-doc

Callers have to read the body to learn what a public routine expects and returns.

## Wrong

```pascal
function Discount(ATotal: Integer): Integer;
begin
  Result := ATotal div 2;
end;
```

## Right

```pascal
unit Ex_missing_doc;

interface

/// <summary>Half of the total, rounded down.</summary>
/// <param name="ATotal">The total in cents.</param>
/// <returns>The discount in cents.</returns>
function Discount(ATotal: Integer): Integer;

implementation

function Discount(ATotal: Integer): Integer;
begin
  Result := ATotal div 2;
end;

end.
```
