---
rule: exception-as-loop-control
units: System.SysUtils, System.Classes
also: bare-except
---

# exception-as-loop-control

An exception is slow, and the debugger stops at each one. Ten thousand lines without a number take minutes. TryStrToInt gives a plain yes or no.

## Wrong

```pascal
procedure PrintNumbers(ALines: TStrings);
var
  Line: string;
  Value: Integer;
begin
  for Line in ALines do
  begin
    try
      Value := StrToInt(Line);
    except
      Value := 0;
    end;
    Writeln(Value);
  end;
end;
```

## Right

```pascal
procedure PrintNumbers(ALines: TStrings);
var
  Line: string;
  Value: Integer;
begin
  for Line in ALines do
  begin
    if not TryStrToInt(Line, Value) then
      Value := 0;
    Writeln(Value);
  end;
end;
```

## Delphi 5

TryStrToInt came with Delphi 6. In older versions use `StrToIntDef(Line, 0)`.
