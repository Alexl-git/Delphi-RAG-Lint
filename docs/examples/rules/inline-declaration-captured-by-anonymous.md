---
rule: inline-declaration-captured-by-anonymous
units: System.SysUtils, System.Generics.Collections
---

# inline-declaration-captured-by-anonymous

The closure keeps the variable, not the value of this pass. All stored procedures can see the value of the last pass.

## Wrong

```pascal
procedure Collect(AActions: TList<TProc>);
begin
  for var I := 1 to 3 do
  begin
    var Number: Integer := I;
    AActions.Add(
      procedure
      begin
        Writeln(Number);
      end);
  end;
end;
```

## Right

```pascal
function PrintAction(ANumber: Integer): TProc;
begin
  Result :=
    procedure
    begin
      Writeln(ANumber);
    end;
end;

procedure Collect(AActions: TList<TProc>);
begin
  for var I := 1 to 3 do
    AActions.Add(PrintAction(I));
end;
```
