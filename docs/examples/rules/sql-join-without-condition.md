---
rule: sql-join-without-condition
units: System.Classes
---

# sql-join-without-condition

Two tables without a condition give every combination of their rows. With real data the result is huge and wrong.

## Wrong

```pascal
procedure SelectOrders(ASQL: TStrings);
begin
  ASQL.Text := 'SELECT C.NAME, O.TOTAL FROM CUSTOMER C, ORDERS O';
end;
```

## Right

```pascal
procedure SelectOrders(ASQL: TStrings);
begin
  ASQL.Text := 'SELECT C.NAME, O.TOTAL FROM CUSTOMER C JOIN ORDERS O ON O.CUSTOMER_ID = C.ID';
end;
```
