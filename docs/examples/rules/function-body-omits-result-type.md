---
rule: function-body-omits-result-type
---

# function-body-omits-result-type

The compiler accepts the short head. The reader of the body has to go up to the declaration to learn what comes back, and a search for `: Currency` does not find this function.

## Wrong

```pascal
type
  TInvoice = class
  private
    FNet: Currency;
  public
    function Total(ARate: Integer): Currency;
    property Net: Currency read FNet write FNet;
  end;

function TInvoice.Total;
begin
  Result := FNet + FNet * ARate / 100;
end;
```

## Right

```pascal
type
  TInvoice = class
  private
    FNet: Currency;
  public
    function Total(ARate: Integer): Currency;
    property Net: Currency read FNet write FNet;
  end;

function TInvoice.Total(ARate: Integer): Currency;
begin
  Result := FNet + FNet * ARate / 100;
end;
```
