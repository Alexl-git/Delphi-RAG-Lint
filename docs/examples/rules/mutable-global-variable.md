---
rule: mutable-global-variable
---

# mutable-global-variable

Every unit can change the value at any time. A wrong value can come from anywhere, and tests and threads get in each other's way.

## Wrong

```pascal
var
  RetryCount: Integer = 3;

function MayRetry(AAttempt: Integer): Boolean;
begin
  Result := AAttempt < RetryCount;
end;
```

## Right

```pascal
const
  RETRY_COUNT = 3;

function MayRetry(AAttempt: Integer): Boolean;
begin
  Result := AAttempt < RETRY_COUNT;
end;
```
