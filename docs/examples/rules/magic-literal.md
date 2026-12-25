---
rule: magic-literal
---

# magic-literal

A number without a name does not say what it stands for, and a change has to find every copy of it.

## Wrong

```pascal
function IsOverdue(ADays: Integer): Boolean;
begin
  Result := ADays > 30;
end;
```

## Right

```pascal
const
  PAYMENT_TERM_DAYS = 30;

function IsOverdue(ADays: Integer): Boolean;
begin
  Result := ADays > PAYMENT_TERM_DAYS;
end;
```
