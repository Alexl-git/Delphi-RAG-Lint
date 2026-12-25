---
rule: public-field
---

# public-field

Every caller can change the field, and the property that fronts it protects nothing.

## Wrong

```pascal
type
  TAccount = class
  public
    FBalance: Integer;
    property Balance: Integer read FBalance;
  end;
```

## Right

```pascal
type
  TAccount = class
  private
    FBalance: Integer;
  public
    procedure Deposit(AAmount: Integer);
    property Balance: Integer read FBalance;
  end;

procedure TAccount.Deposit(AAmount: Integer);
begin
  Inc(FBalance, AAmount);
end;
```
