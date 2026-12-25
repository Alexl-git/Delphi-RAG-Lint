---
rule: routine-nesting-depth
---

# routine-nesting-depth

Routines inside routines inside routines share variables across several levels. They are hard to read and impossible to test alone.

## Wrong

```pascal
procedure PrintReport(ARows: Integer);

  procedure PrintPage;

    procedure PrintBlock;

      procedure PrintRow;
      begin
        Writeln(ARows);
      end;

    begin
      PrintRow;
    end;

  begin
    PrintBlock;
  end;

begin
  PrintPage;
end;
```

## Right

```pascal
procedure PrintRow(ARow: Integer);
begin
  Writeln(ARow);
end;

procedure PrintReport(ARows: Integer);
var
  Row: Integer;
begin
  for Row := 1 to ARows do
    PrintRow(Row);
end;
```
