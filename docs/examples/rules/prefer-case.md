---
rule: prefer-case
---

# prefer-case

A chain of comparisons with the same variable has to be read to the end to see that all branches belong together. case shows it, and the compiler rejects double values.

## Wrong

```pascal
type
  TState = (stNew, stOpen, stClosed, stLocked);

function Caption(AState: TState): string;
begin
  if AState = stNew then
    Result := 'new'
  else if AState = stOpen then
    Result := 'open'
  else if AState = stClosed then
    Result := 'closed'
  else
    Result := '';
end;
```

## Right

```pascal
type
  TState = (stNew, stOpen, stClosed, stLocked);

function Caption(AState: TState): string;
begin
  case AState of
    stNew: Result := 'new';
    stOpen: Result := 'open';
    stClosed: Result := 'closed';
  else
    Result := '';
  end;
end;
```
