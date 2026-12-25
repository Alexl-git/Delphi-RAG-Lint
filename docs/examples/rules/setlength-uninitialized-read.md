---
rule: setlength-uninitialized-read
scope: project
---

# setlength-uninitialized-read

SetLength on a string does not fill the new characters. Reading it at once gives whatever was in memory.

## Wrong

```pascal
function Blanks(ACount: Integer): string;
var
  S: string;
begin
  SetLength(S, ACount);
  Result := S;
end;
```

## Right

```pascal
function Blanks(ACount: Integer): string;
begin
  Result := StringOfChar(' ', ACount);
end;
```
