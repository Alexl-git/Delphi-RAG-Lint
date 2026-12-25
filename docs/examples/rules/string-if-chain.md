---
rule: string-if-chain
---

# string-if-chain

A long chain of comparisons with the same string is hard to scan and every new value makes it longer.

## Wrong

```pascal
function ExitCode(const ACommand: string): Integer;
begin
  if ACommand = 'open' then
    Result := 1
  else if ACommand = 'save' then
    Result := 2
  else if ACommand = 'print' then
    Result := 3
  else if ACommand = 'close' then
    Result := 4
  else
    Result := 0;
end;
```

## Right

```pascal
function ExitCode(const ACommand: string): Integer;
const
  COMMANDS: array[0..3] of string = ('open', 'save', 'print', 'close');
var
  I: Integer;
begin
  Result := 0;
  for I := Low(COMMANDS) to High(COMMANDS) do
    if ACommand = COMMANDS[I] then
      Exit(I + 1);
end;
```

## Delphi 5

`Exit(Value)` came with Delphi 2009; in Delphi 5 assign Result and call Exit.
