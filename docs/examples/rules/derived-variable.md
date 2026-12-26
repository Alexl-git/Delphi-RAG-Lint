---
rule: derived-variable
---

# derived-variable

The total has to be calculated again at every place that changes a part of it. The third place will forget it. A function is always right.

## Wrong

```pascal
type
  TOrderLine = class
  strict private
    FCount: Integer;
    FPrice: Integer;
    FTotal: Integer;
  public
    procedure SetCount(AValue: Integer);
    procedure SetPrice(AValue: Integer);
    property Total: Integer read FTotal;
  end;

procedure TOrderLine.SetCount(AValue: Integer);
begin
  FCount := AValue;
  FTotal := FCount * FPrice;
end;

procedure TOrderLine.SetPrice(AValue: Integer);
begin
  FPrice := AValue;
  FTotal := FCount * FPrice;
end;
```

## Right

```pascal
type
  TOrderLine = class
  strict private
    FCount: Integer;
    FPrice: Integer;
  public
    function Total: Integer;
    property Count: Integer read FCount write FCount;
    property Price: Integer read FPrice write FPrice;
  end;

function TOrderLine.Total: Integer;
begin
  Result := FCount * FPrice;
end;
```

## Delphi 5

`strict private` came with Delphi 2005. In older versions write `private`.
