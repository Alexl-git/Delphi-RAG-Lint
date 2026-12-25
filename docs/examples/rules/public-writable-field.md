---
rule: public-writable-field
---

# public-writable-field

Every caller can change the field at any time. A property can check the value or be made read-only later without breaking callers.

## Wrong

```pascal
type
  TAccount = class
  public
    Balance: Integer;
  end;
```

## Right

```pascal
type
  TAccount = class
  private
    FBalance: Integer;
  public
    property Balance: Integer read FBalance;
  end;
```
