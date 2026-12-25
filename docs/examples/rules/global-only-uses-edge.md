---
rule: global-only-uses-edge
scope: project
also: mutable-global-variable, uses-global-census
---

# global-only-uses-edge

One global variable is all that ties the two units together. Passing the value in removes the dependency, and the routine can be tested alone.

## Wrong

```pascal
unit Settings;

interface

var
  RetryLimit: Integer = 3;

implementation

end.
```

```pascal
unit Sender;

interface

function MayRetry(AAttempt: Integer): Boolean;

implementation

uses
  Settings;

function MayRetry(AAttempt: Integer): Boolean;
begin
  Result := AAttempt < RetryLimit;
end;

end.
```

## Right

```pascal
unit Sender;

interface

function MayRetry(AAttempt, ARetryLimit: Integer): Boolean;

implementation

function MayRetry(AAttempt, ARetryLimit: Integer): Boolean;
begin
  Result := AAttempt < ARetryLimit;
end;

end.
```
