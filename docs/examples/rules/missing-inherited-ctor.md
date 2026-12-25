---
rule: missing-inherited-ctor
units: System.Classes
---

# missing-inherited-ctor

Without inherited the base class is never set up. Its fields stay nil, and the first method that uses them fails.

## Wrong

```pascal
type
  TNameList = class(TStringList)
  public
    constructor Create;
  end;

constructor TNameList.Create;
begin
  Sorted := True;
end;
```

## Right

```pascal
type
  TNameList = class(TStringList)
  public
    constructor Create;
  end;

constructor TNameList.Create;
begin
  inherited Create;
  Sorted := True;
end;
```
