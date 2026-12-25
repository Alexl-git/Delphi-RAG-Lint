---
rule: closure-captures-loop-local
units: System.SysUtils, System.Generics.Collections
---

# closure-captures-loop-local

An anonymous method captures the variable, not its value. All three run after the loop and print 3. A function call makes a new variable for each of them.

## Wrong

```pascal
procedure FillQueue(AQueue: TList<TProc>);
var
  I: Integer;
  Number: Integer;
begin
  for I := 1 to 3 do
  begin
    Number := I;
    AQueue.Add(
      procedure
      begin
        Writeln(Number);
      end);
  end;
end;
```

## Right

```pascal
function PrintJob(ANumber: Integer): TProc;
begin
  Result :=
    procedure
    begin
      Writeln(ANumber);
    end;
end;

procedure FillQueue(AQueue: TList<TProc>);
var
  I: Integer;
begin
  for I := 1 to 3 do
    AQueue.Add(PrintJob(I));
end;
```

## Delphi 5

Anonymous methods need Delphi 2009. In older versions use a small object with a method and a field for the number.
