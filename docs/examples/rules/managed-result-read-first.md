---
rule: managed-result-read-first
---

# managed-result-read-first

A string Result does not start empty: the compiler passes in the variable of the caller. Called in a loop, this function returns the text of the call before with the new text behind it.

## Wrong

```pascal
function StatusText(AActive, ALocked: Boolean): string;
begin
  if AActive then
    Result := Result + 'active ';
  if ALocked then
    Result := Result + 'locked ';
end;
```

## Right

```pascal
function StatusText(AActive, ALocked: Boolean): string;
begin
  Result := '';
  if AActive then
    Result := Result + 'active ';
  if ALocked then
    Result := Result + 'locked ';
end;
```
