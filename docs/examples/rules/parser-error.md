---
rule: parser-error
also: syntax-error
wrong-no-compile: the wrong version is a syntax error
---

# parser-error

A file the parser cannot read is not analysed completely. Findings and symbols from the broken part are missing.

## Wrong

```pascal
procedure Show(ACount: Integer);
begin
  if ACount > then
    Writeln(ACount);
end;
```

## Right

```pascal
procedure Show(ACount: Integer);
begin
  if ACount > 0 then
    Writeln(ACount);
end;
```
