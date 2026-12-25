---
rule: enum-raw-literal
---

# enum-raw-literal

The letter B says nothing, and when the enumeration changes, it silently means another value. The name of the value does not need a decoder.

## Wrong

```pascal
type
  TPayment = (pmCash = 65, pmBank = 66);

function IsBank(APayment: TPayment): Boolean;
begin
  Result := Char(APayment) = 'B';
end;
```

## Right

```pascal
type
  TPayment = (pmCash = 65, pmBank = 66);

function IsBank(APayment: TPayment): Boolean;
begin
  Result := APayment = pmBank;
end;
```
