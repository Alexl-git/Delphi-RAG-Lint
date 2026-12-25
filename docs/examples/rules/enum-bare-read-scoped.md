---
rule: enum-bare-read-scoped
scope: project
also: unused-enum-value
---

# enum-bare-read-scoped

With $SCOPEDENUMS ON the short name is not the value of the enumeration. Here the compiler takes the constant of the same name, and the comparison asks for something else.

## Wrong

```pascal
{$SCOPEDENUMS ON}
type
  TLevel = (Low, Medium, High);

const
  Medium: TLevel = TLevel.High;

function MayWait(ALevel: TLevel): Boolean;
begin
  Result := (ALevel <> TLevel.High) and ((ALevel = TLevel.Low) or (ALevel = Medium));
end;
```

## Right

```pascal
{$SCOPEDENUMS ON}
type
  TLevel = (Low, Medium, High);

function MayWait(ALevel: TLevel): Boolean;
begin
  Result := (ALevel <> TLevel.High) and ((ALevel = TLevel.Low) or (ALevel = TLevel.Medium));
end;
```

## Delphi 5

Scoped enumerations came with Delphi 2009. In older versions a prefix keeps the names apart: `lvLow, lvMedium, lvHigh`.
