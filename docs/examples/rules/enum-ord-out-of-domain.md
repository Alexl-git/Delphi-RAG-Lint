---
rule: enum-ord-out-of-domain
units: Data.DB
no-proof: the rule needs a list of the enumeration columns of your database
---

# enum-ord-out-of-domain

The column holds the numbers 0 to 2. The 7 is accepted by the database, and the next program that reads the row makes a value of it that does not exist.

## Wrong

```pascal
type
  TOrderState = (osOpen, osShipped, osPaid);

procedure MarkPaid(AOrders: TDataSet);
begin
  AOrders.Edit;
  AOrders.FieldByName('STATE').AsInteger := 7;
  AOrders.Post;
end;
```

## Right

```pascal
type
  TOrderState = (osOpen, osShipped, osPaid);

procedure MarkPaid(AOrders: TDataSet);
begin
  AOrders.Edit;
  AOrders.FieldByName('STATE').AsInteger := Ord(osPaid);
  AOrders.Post;
end;
```
