---
rule: task-captures-modified-local
units: System.Threading, System.SysUtils
---

# task-captures-modified-local

The task reads the variable when it runs, not when it is started. By then the variable may hold the next value.

## Wrong

```pascal
procedure Start;
var
  Number: Integer;
begin
  Number := 1;
  TTask.Run(
    procedure
    begin
      try
        Writeln(Number);
      except
        on E: Exception do
          Writeln(E.Message);
      end;
    end);
  Number := 2;
end;
```

## Right

```pascal
procedure Run(ANumber: Integer);
begin
  TTask.Run(
    procedure
    begin
      try
        Writeln(ANumber);
      except
        on E: Exception do
          Writeln(E.Message);
      end;
    end);
end;

procedure Start;
begin
  Run(1);
end;
```
