---
rule: argument-narrows
scope: project
---

# argument-narrows

The parameter is an Integer, the value an Int64. The compiler cuts off the upper half without a word: a file of 5 GB arrives as 1 GB.

## Wrong

```pascal
procedure ReserveSpace(ABytes: Integer);
begin
  Writeln(ABytes);
end;

procedure PrepareCopy(AFileSize: Int64);
begin
  ReserveSpace(AFileSize);
end;
```

## Right

```pascal
procedure ReserveSpace(ABytes: Int64);
begin
  Writeln(ABytes);
end;

procedure PrepareCopy(AFileSize: Int64);
begin
  ReserveSpace(AFileSize);
end;
```
