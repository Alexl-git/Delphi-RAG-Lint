---
rule: used-as-enum
scope: project
also: prefer-case
---

# used-as-enum

A variable that only holds a fixed set of codes is an enumeration. The type lets the compiler check the values.

## Wrong

```pascal
procedure Show(AState: Integer);
begin
  if AState = 1 then
    Writeln('new')
  else if AState = 2 then
    Writeln('open')
  else if AState = 3 then
    Writeln('closed');
end;
```

## Right

```pascal
type
  TState = (stNew, stOpen, stClosed);

procedure Show(AState: TState);
const
  NAMES: array[TState] of string = ('new', 'open', 'closed');
begin
  Writeln(NAMES[AState]);
end;
```
