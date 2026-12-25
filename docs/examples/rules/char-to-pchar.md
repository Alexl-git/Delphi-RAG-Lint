---
rule: char-to-pchar
units: Winapi.Windows
---

# char-to-pchar

A Char is a number, and the cast takes that number for an address. Windows reads memory at address 65 and the program stops with an access violation.

## Wrong

```pascal
procedure ShowDrive(ALetter: Char);
begin
  SetConsoleTitle(PChar(ALetter));
end;
```

## Right

```pascal
procedure ShowDrive(ALetter: Char);
begin
  SetConsoleTitle(PChar(string(ALetter)));
end;
```
