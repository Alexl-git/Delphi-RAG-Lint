---
rule: sql-select-star
units: FireDAC.Comp.Client, FireDAC.Stan.Param, Data.DB
---

# sql-select-star

SELECT * returns whatever the table has today. A new or renamed column changes what the program receives.

## Wrong

```pascal
procedure OpenCustomers(AQuery: TFDQuery);
begin
  AQuery.SQL.Text := 'SELECT * FROM CUSTOMER';
  AQuery.Open;
end;
```

## Right

```pascal
procedure OpenCustomers(AQuery: TFDQuery);
begin
  AQuery.SQL.Text := 'SELECT ID, NAME, CITY FROM CUSTOMER';
  AQuery.Open;
end;
```
