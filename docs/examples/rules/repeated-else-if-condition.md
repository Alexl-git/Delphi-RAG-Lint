---
rule: repeated-else-if-condition
---

# repeated-else-if-condition

The second branch with the same condition can never run. One of the two conditions is a copy that was not edited.

## Wrong

```pascal
function CommandCode(const ACommand: string): Integer;
begin
  if ACommand = 'open' then
    Result := 1
  else if ACommand = 'open' then
    Result := 2
  else
    Result := 0;
end;
```

## Right

```pascal
function CommandCode(const ACommand: string): Integer;
begin
  if ACommand = 'open' then
    Result := 1
  else if ACommand = 'close' then
    Result := 2
  else
    Result := 0;
end;
```
