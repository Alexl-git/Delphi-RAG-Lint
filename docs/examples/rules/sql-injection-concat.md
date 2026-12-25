---
rule: sql-injection-concat
units: System.Classes
---

# sql-injection-concat

Text from the user becomes part of the statement. A quote in a name breaks the query, and crafted input reads or deletes data.

## Wrong

```pascal
procedure SelectCustomer(ASQL: TStrings; const AName: string);
begin
  ASQL.Text := 'SELECT ID FROM CUSTOMER WHERE NAME = ''' + AName + '''';
end;
```

## Right

```pascal
procedure SelectCustomer(ASQL: TStrings);
begin
  ASQL.Text := 'SELECT ID FROM CUSTOMER WHERE NAME = :NAME';
end;
```
