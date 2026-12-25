---
rule: local-shadows-field
also: field-name-prefix
---

# local-shadows-field

Inside the method the name means the local variable. The field keeps its old value, and the assignment looks as if it had set it.

## Wrong

```pascal
type
  TAccount = class
  private
    Balance: Integer;
  public
    procedure Add(AAmount: Integer);
  end;

procedure TAccount.Add(AAmount: Integer);
var
  Balance: Integer;
begin
  Balance := AAmount;
  Writeln(Balance);
end;
```

## Right

```pascal
type
  TAccount = class
  private
    FBalance: Integer;
  public
    procedure Add(AAmount: Integer);
  end;

procedure TAccount.Add(AAmount: Integer);
begin
  Inc(FBalance, AAmount);
  Writeln(FBalance);
end;
```
