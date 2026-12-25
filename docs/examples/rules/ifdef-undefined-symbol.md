---
rule: ifdef-undefined-symbol
no-proof: the rule compares with the symbols of a project file
---

# ifdef-undefined-symbol

No build defines this symbol, so the branch is never compiled. Usually the name is mistyped.

## Wrong

```pascal
procedure Start;
begin
  {$IFDEF DEUBG}
  Writeln('debug build');
  {$ENDIF}
end;
```

## Right

```pascal
procedure Start;
begin
  {$IFDEF DEBUG}
  Writeln('debug build');
  {$ENDIF}
end;
```
