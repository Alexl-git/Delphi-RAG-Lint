---
rule: sql-joined-without-space
units: System.Classes
---

# sql-joined-without-space

The two strings are joined as they are: CUSTOMERWHERE is one word, and the statement fails when it runs.

## Wrong

```pascal
procedure SelectActive(ASQL: TStrings);
begin
  ASQL.Text := 'SELECT ID, NAME FROM CUSTOMER' +
    'WHERE ACTIVE = 1';
end;
```

## Right

```pascal
procedure SelectActive(ASQL: TStrings);
begin
  ASQL.Text := 'SELECT ID, NAME FROM CUSTOMER ' +
    'WHERE ACTIVE = 1';
end;
```
