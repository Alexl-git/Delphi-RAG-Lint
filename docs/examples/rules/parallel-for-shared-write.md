---
rule: parallel-for-shared-write
units: System.Threading, System.SyncObjs
---

# parallel-for-shared-write

Several threads change the same variable at once. Additions get lost and the result differs from run to run.

## Wrong

```pascal
function SumUp(const AValues: TArray<Integer>): Integer;
var
  Total: Integer;
begin
  Total := 0;
  TParallel.For(0, High(AValues),
    procedure(AIndex: Integer)
    begin
      Total := Total + AValues[AIndex];
    end);
  Result := Total;
end;
```

## Right

```pascal
function SumUp(const AValues: TArray<Integer>): Integer;
var
  Total: Integer;
begin
  Total := 0;
  TParallel.For(0, High(AValues),
    procedure(AIndex: Integer)
    begin
      TInterlocked.Add(Total, AValues[AIndex]);
    end);
  Result := Total;
end;
```
