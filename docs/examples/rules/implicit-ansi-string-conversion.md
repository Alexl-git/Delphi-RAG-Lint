---
rule: implicit-ansi-string-conversion
scope: project
---

# implicit-ansi-string-conversion

The assignment converts to the code page of the machine. Characters outside it are replaced by question marks.

## Wrong

```pascal
procedure Store(const AName: string);
var
  Field: AnsiString;
begin
  Field := AName;
  Writeln(Field);
end;
```

## Right

```pascal
procedure Store(const AName: string);
var
  Field: UTF8String;
begin
  Field := UTF8String(AName);
  Writeln(string(Field));
end;
```
