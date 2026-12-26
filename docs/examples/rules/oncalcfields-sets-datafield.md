---
rule: oncalcfields-sets-datafield
scope: project
---

# oncalcfields-sets-datafield

OnCalcFields runs while the dataset is reading. Writing a stored field there raises, or changes data that the user never edited. A field that is only computed for the screen has FieldKind = fkCalculated.

## Wrong

```pascal Orders.Form.pas
unit Orders.Form;

interface

uses
  System.Classes, Data.DB, Datasnap.DBClient, Vcl.Forms;

type
  TOrderForm = class(TForm)
    Orders: TClientDataSet;
    OrdersPRICE: TCurrencyField;
    OrdersTOTAL: TCurrencyField;
    procedure OrdersCalcFields(DataSet: TDataSet);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.OrdersCalcFields(DataSet: TDataSet);
begin
  OrdersTOTAL.Value := OrdersPRICE.Value * 2;
end;

end.
```

```dfm Orders.Form.dfm
object OrderForm: TOrderForm
  object Orders: TClientDataSet
    OnCalcFields = OrdersCalcFields
    object OrdersPRICE: TCurrencyField
      FieldName = 'PRICE'
    end
    object OrdersTOTAL: TCurrencyField
      FieldName = 'TOTAL'
    end
  end
end
```

## Right

```pascal Orders.Form.pas
unit Orders.Form;

interface

uses
  System.Classes, Data.DB, Datasnap.DBClient, Vcl.Forms;

type
  TOrderForm = class(TForm)
    Orders: TClientDataSet;
    OrdersPRICE: TCurrencyField;
    OrdersTOTAL: TCurrencyField;
    procedure OrdersCalcFields(DataSet: TDataSet);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.OrdersCalcFields(DataSet: TDataSet);
begin
  OrdersTOTAL.Value := OrdersPRICE.Value * 2;
end;

end.
```

```dfm Orders.Form.dfm
object OrderForm: TOrderForm
  object Orders: TClientDataSet
    OnCalcFields = OrdersCalcFields
    object OrdersPRICE: TCurrencyField
      FieldName = 'PRICE'
    end
    object OrdersTOTAL: TCurrencyField
      FieldKind = fkCalculated
      FieldName = 'TOTAL'
    end
  end
end
```
