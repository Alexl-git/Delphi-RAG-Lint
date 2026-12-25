---
rule: trivial-accessor
---

# trivial-accessor

A getter that only returns the field adds code without adding behaviour. The property can read the field directly.

## Wrong

```pascal
type
  TItem = class
  private
    FName: string;
    function GetName: string;
  public
    property Name: string read GetName write FName;
  end;

function TItem.GetName: string;
begin
  Result := FName;
end;
```

## Right

```pascal
type
  TItem = class
  private
    FName: string;
  public
    property Name: string read FName write FName;
  end;
```
