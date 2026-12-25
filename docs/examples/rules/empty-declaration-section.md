---
rule: empty-declaration-section
---

# empty-declaration-section

Empty headings are left over from the template of the IDE. The reader looks for something that is not there.

## Wrong

```pascal
type
  TCounter = class
  private
  protected
  public
    function Next(AValue: Integer): Integer;
  end;

function TCounter.Next(AValue: Integer): Integer;
begin
  Result := AValue + 1;
end;
```

## Right

```pascal
type
  TCounter = class
  public
    function Next(AValue: Integer): Integer;
  end;

function TCounter.Next(AValue: Integer): Integer;
begin
  Result := AValue + 1;
end;
```
