---
rule: read-never-assigned
scope: project
also: referenced-never-set
---

# read-never-assigned

A field that is read but never assigned always holds 0, nil or an empty string. The code compiles and runs, and the setting it stands for has no effect.

## Wrong

```pascal
type
  TRetry = class
  private
    FMaxTries: Integer;
  public
    function MayRetry(ATries: Integer): Boolean;
  end;

function TRetry.MayRetry(ATries: Integer): Boolean;
begin
  Result := ATries < FMaxTries;
end;
```

## Right

```pascal
type
  TRetry = class
  private
    FMaxTries: Integer;
  public
    constructor Create(AMaxTries: Integer);
    function MayRetry(ATries: Integer): Boolean;
  end;

constructor TRetry.Create(AMaxTries: Integer);
begin
  inherited Create;
  FMaxTries := AMaxTries;
end;

function TRetry.MayRetry(ATries: Integer): Boolean;
begin
  Result := ATries < FMaxTries;
end;
```
