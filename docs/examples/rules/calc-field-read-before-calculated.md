---
rule: calc-field-read-before-calculated
---

# calc-field-read-before-calculated

The dataset empties all calculated fields before each call. The tax is calculated from a total that is not there yet, so it is always 0.

## Wrong

```pascal
unit OrderData;

interface

uses
  System.Classes, Data.DB, Datasnap.DBClient;

type
  TOrderModule = class(TDataModule)
    Orders: TClientDataSet;
    OrdersPrice: TIntegerField;
    OrdersTotal: TIntegerField;
    OrdersTax: TIntegerField;
    procedure OrdersCalcFields(ADataSet: TDataSet);
  end;

implementation

{$R *.dfm}

procedure TOrderModule.OrdersCalcFields(ADataSet: TDataSet);
begin
  OrdersTax.AsInteger := OrdersTotal.AsInteger div 5;
  OrdersTotal.AsInteger := OrdersPrice.AsInteger * 2;
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TClientDataSet
    OnCalcFields = OrdersCalcFields
    object OrdersPrice: TIntegerField
      FieldName = 'PRICE'
    end
    object OrdersTotal: TIntegerField
      FieldKind = fkCalculated
      FieldName = 'TOTAL'
      Calculated = True
    end
    object OrdersTax: TIntegerField
      FieldKind = fkCalculated
      FieldName = 'TAX'
      Calculated = True
    end
  end
end
```

## Right

```pascal
unit OrderData;

interface

uses
  System.Classes, Data.DB, Datasnap.DBClient;

type
  TOrderModule = class(TDataModule)
    Orders: TClientDataSet;
    OrdersPrice: TIntegerField;
    OrdersTotal: TIntegerField;
    OrdersTax: TIntegerField;
    procedure OrdersCalcFields(ADataSet: TDataSet);
  end;

implementation

{$R *.dfm}

procedure TOrderModule.OrdersCalcFields(ADataSet: TDataSet);
begin
  OrdersTotal.AsInteger := OrdersPrice.AsInteger * 2;
  OrdersTax.AsInteger := OrdersTotal.AsInteger div 5;
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TClientDataSet
    OnCalcFields = OrdersCalcFields
    object OrdersPrice: TIntegerField
      FieldName = 'PRICE'
    end
    object OrdersTotal: TIntegerField
      FieldKind = fkCalculated
      FieldName = 'TOTAL'
      Calculated = True
    end
    object OrdersTax: TIntegerField
      FieldKind = fkCalculated
      FieldName = 'TAX'
      Calculated = True
    end
  end
end
```
