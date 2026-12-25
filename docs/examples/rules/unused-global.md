---
rule: unused-global
scope: project
---

# unused-global

A constant or variable that nothing uses is left over from a change and makes the reader look for its use.

## Wrong

```pascal
unit Prices;

interface

function Gross(ANet: Currency): Currency;

implementation

const
  TAX_RATE = 0.2;
  OLD_RATE = 0.18;

function Gross(ANet: Currency): Currency;
begin
  Result := ANet * (1 + TAX_RATE);
end;

end.
```

## Right

```pascal
unit Prices;

interface

function Gross(ANet: Currency): Currency;

implementation

const
  TAX_RATE = 0.2;

function Gross(ANet: Currency): Currency;
begin
  Result := ANet * (1 + TAX_RATE);
end;

end.
```
