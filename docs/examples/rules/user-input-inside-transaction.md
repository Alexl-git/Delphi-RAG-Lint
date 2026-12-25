---
rule: user-input-inside-transaction
units: FireDAC.Comp.Client, Vcl.Forms
scope: project
library: yes
---

# user-input-inside-transaction

ProcessMessages also runs the clicks that wait. The user can start the same work again, or close the program, while the transaction is open.

## Wrong

```pascal
procedure CloseOrders(AConnection: TFDConnection);
begin
  AConnection.StartTransaction;
  try
    AConnection.ExecSQL('update ORDERS set STATE = 2 where STATE = 1');
    Application.ProcessMessages;
    AConnection.ExecSQL('delete from CART where STATE = 1');
    AConnection.Commit;
  except
    AConnection.Rollback;
    raise;
  end;
end;
```

## Right

```pascal
procedure CloseOrders(AConnection: TFDConnection);
begin
  AConnection.StartTransaction;
  try
    AConnection.ExecSQL('update ORDERS set STATE = 2 where STATE = 1');
    AConnection.ExecSQL('delete from CART where STATE = 1');
    AConnection.Commit;
  except
    AConnection.Rollback;
    raise;
  end;
  Application.ProcessMessages;
end;
```
