---
rule: unchecked-conversion
units: System.SysUtils, Vcl.StdCtrls
---

# unchecked-conversion

Text that the user typed may not be a number. StrToInt then raises an exception with a technical message.

## Wrong

```pascal
function Quantity(AEdit: TEdit): Integer;
begin
  Result := StrToInt(AEdit.Text);
end;
```

## Right

```pascal
function Quantity(AEdit: TEdit): Integer;
begin
  if not TryStrToInt(AEdit.Text, Result) then
    Result := 0;
end;
```

## Delphi 5

The TryStrTo functions came with Delphi 6. In Delphi 5 use StrToIntDef for a whole number. For a date or an amount catch EConvertError and tell the user.
