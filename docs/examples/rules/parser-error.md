---
rule: parser-error
wrong-no-compile: the wrong version is a syntax error
---

# parser-error

A file the parser cannot read is not analysed completely. Findings and symbols from the broken part are missing. The rule syntax-error names such a place too and then stands alone; it leaves out code between conditional directives, and there parser-error reports it.

## Wrong

```pascal
procedure Show(ACount: Integer);
begin
  {$IFNDEF DEMO}
  if ACount > then
    Writeln(ACount);
  {$ENDIF}
end;
```

## Right

```pascal
procedure Show(ACount: Integer);
begin
  {$IFNDEF DEMO}
  if ACount > 0 then
    Writeln(ACount);
  {$ENDIF}
end;
```
