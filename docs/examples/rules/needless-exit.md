---
rule: needless-exit
also: redundant-continue-exit
---

# needless-exit

The routine ends there anyway. The reader looks for code after it that should be skipped.

## Wrong

```pascal
procedure Report(ACount: Integer);
begin
  Writeln(ACount);
  Exit;
end;
```

## Right

```pascal
procedure Report(ACount: Integer);
begin
  Writeln(ACount);
end;
```
