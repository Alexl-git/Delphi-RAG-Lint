---
rule: property-getter-with-effect
scope: project
---

# property-getter-with-effect

Reading a property changes the object. A debugger watch or a second read gives another result.

## Wrong

```pascal
type
  TTicket = class
  private
    FNumber: Integer;
    function GetNumber: Integer;
  public
    property Number: Integer read GetNumber;
  end;

function TTicket.GetNumber: Integer;
begin
  Inc(FNumber);
  Result := FNumber;
end;
```

## Right

```pascal
type
  TTicket = class
  private
    FNumber: Integer;
  public
    function TakeNumber: Integer;
    property Number: Integer read FNumber;
  end;

function TTicket.TakeNumber: Integer;
begin
  Inc(FNumber);
  Result := FNumber;
end;
```
