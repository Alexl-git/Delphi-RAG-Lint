---
rule: sql-insert-without-columns
units: System.Classes
---

# sql-insert-without-columns

Without a column list the values are matched by position. A column added to the table later makes the statement fail or fill the wrong columns.

## Wrong

```pascal
procedure PrepareInsert(ASQL: TStrings);
begin
  ASQL.Text := 'INSERT INTO CUSTOMER VALUES (:ID, :NAME, :CITY)';
end;
```

## Right

```pascal
procedure PrepareInsert(ASQL: TStrings);
begin
  ASQL.Text := 'INSERT INTO CUSTOMER (ID, NAME, CITY) VALUES (:ID, :NAME, :CITY)';
end;
```
