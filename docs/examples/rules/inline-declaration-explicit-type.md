---
rule: inline-declaration-explicit-type
---

# inline-declaration-explicit-type

The reader has to look up what the function returns to know the type, and a change there silently changes this code.

## Wrong

```pascal
procedure Show(const AText: string);
begin
  var Count := Length(AText);
  Writeln(Count);
end;
```

## Right

```pascal
procedure Show(const AText: string);
begin
  var Count: Integer := Length(AText);
  Writeln(Count);
end;
```

## Delphi 5

Inline declarations came with Delphi 10.3; declare the variable in the var block.
