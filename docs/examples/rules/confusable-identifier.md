---
rule: confusable-identifier
also: local-var-casing
---

# confusable-identifier

Two names that differ by one underscore are read as the same name. Sooner or later somebody uses the wrong one, and the compiler is content.

## Wrong

```pascal
function PageCount(ARows, ASize: Integer): Integer;
var
  RowCount: Integer;
  Row_Count: Integer;
begin
  RowCount := ARows + ASize - 1;
  Row_Count := ASize;
  Result := RowCount div Row_Count;
end;
```

## Right

```pascal
function PageCount(ARows, ASize: Integer): Integer;
var
  RoundedRows: Integer;
  RowsPerPage: Integer;
begin
  RoundedRows := ARows + ASize - 1;
  RowsPerPage := ASize;
  Result := RoundedRows div RowsPerPage;
end;
```
