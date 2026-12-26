---
rule: warning-message-off-not-restored
---

# warning-message-off-not-restored

The message was switched off for one routine that calls an old one on purpose. It stays off for the rest of the unit: the next call of a deprecated routine is compiled without a word.

## Wrong

```pascal
unit OldTotals;

interface

function OldTotal(ACount: Integer): Integer; deprecated 'Use Total';
function Total(ACount: Integer): Integer;
function BothAgree(ACount: Integer): Boolean;
function Shown(ACount: Integer): Integer;

implementation

function OldTotal(ACount: Integer): Integer;
begin
  Result := ACount * 2;
end;

function Total(ACount: Integer): Integer;
begin
  Result := ACount + ACount;
end;

{$WARN SYMBOL_DEPRECATED OFF}
function BothAgree(ACount: Integer): Boolean;
begin
  Result := OldTotal(ACount) = Total(ACount);
end;

function Shown(ACount: Integer): Integer;
begin
  Result := OldTotal(ACount) + 1;
end;

end.
```

## Right

```pascal
unit OldTotals;

interface

function OldTotal(ACount: Integer): Integer; deprecated 'Use Total';
function Total(ACount: Integer): Integer;
function BothAgree(ACount: Integer): Boolean;
function Shown(ACount: Integer): Integer;

implementation

function OldTotal(ACount: Integer): Integer;
begin
  Result := ACount * 2;
end;

function Total(ACount: Integer): Integer;
begin
  Result := ACount + ACount;
end;

{$WARN SYMBOL_DEPRECATED OFF}
function BothAgree(ACount: Integer): Boolean;
begin
  Result := OldTotal(ACount) = Total(ACount);
end;
{$WARN SYMBOL_DEPRECATED DEFAULT}

function Shown(ACount: Integer): Integer;
begin
  Result := Total(ACount) + 1;
end;

end.
```

## Delphi 5

Delphi 5 has no `$WARN`: only `{$WARNINGS OFF}` and `{$WARNINGS ON}`, for all messages at once.
