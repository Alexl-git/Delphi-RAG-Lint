---
rule: argument-exception-unknown-parameter
units: System.SysUtils
---

# argument-exception-unknown-parameter

The message names a parameter that was renamed long ago. The caller looks for ACount in the documentation and does not find it. With nameof the compiler checks the name.

## Wrong

```pascal
procedure SetPageSize(ARows: Integer);
begin
  if ARows <= 0 then
    raise EArgumentOutOfRangeException.Create('ACount');
  Writeln(ARows);
end;
```

## Right

```pascal
procedure SetPageSize(ARows: Integer);
begin
  if ARows <= 0 then
    raise EArgumentOutOfRangeException.Create(nameof(ARows));
  Writeln(ARows);
end;
```

## Delphi 5

nameof came with Delphi 13. In older versions write the name as a text: `'ARows'`.
