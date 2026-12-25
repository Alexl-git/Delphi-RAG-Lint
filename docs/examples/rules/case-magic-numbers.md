---
rule: case-magic-numbers
---

# case-magic-numbers

What is status 2? Nobody knows without the database manual, and a new status is easily forgotten. An enumeration names the values.

## Wrong

```pascal
function StatusText(AStatus: Integer): string;
begin
  case AStatus of
    1: Result := 'open';
    2: Result := 'shipped';
    3: Result := 'paid';
  else
    Result := 'unknown';
  end;
end;
```

## Right

```pascal
type
  TOrderStatus = (osUnknown, osOpen, osShipped, osPaid);

function StatusText(AStatus: TOrderStatus): string;
begin
  case AStatus of
    osOpen: Result := 'open';
    osShipped: Result := 'shipped';
    osPaid: Result := 'paid';
  else
    Result := 'unknown';
  end;
end;
```
