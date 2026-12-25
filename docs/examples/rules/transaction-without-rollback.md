---
rule: transaction-without-rollback
units: FireDAC.Comp.Client, System.SysUtils
also: begin-end-pair-not-in-finally
---

# transaction-without-rollback

Without a rollback a failed statement leaves the transaction open. Locks stay, and later commits write half of the work.

## Wrong

```pascal
procedure Transfer(AConnection: TFDConnection);
begin
  AConnection.StartTransaction;
  try
    AConnection.ExecSQL('UPDATE ACCOUNT SET BALANCE = BALANCE - 1 WHERE ID = 1');
    AConnection.Commit;
  except
    on E: Exception do
      Writeln(E.Message);
  end;
end;
```

## Right

```pascal
procedure Transfer(AConnection: TFDConnection);
begin
  AConnection.StartTransaction;
  try
    AConnection.ExecSQL('UPDATE ACCOUNT SET BALANCE = BALANCE - 1 WHERE ID = 1');
    AConnection.Commit;
  except
    AConnection.Rollback;
    raise;
  end;
end;
```
