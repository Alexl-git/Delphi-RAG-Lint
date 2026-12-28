---
rule: dataset-field-unknown
scope: project
library: yes
---

# dataset-field-unknown

A dataset with fields from the Fields Editor has these fields and no others, whatever the SELECT returns. FieldByName for another name raises an exception when the line runs, not when you compile. Correct the name, or add the field in the Fields Editor.

## Wrong

```pascal
unit OrderData;

interface

uses
  Vcl.Forms, Data.DB, Datasnap.DBClient, System.SysUtils;

type
  TOrderForm = class(TForm)
    Orders: TClientDataSet;
    OrdersPRICE: TFloatField;
    OrdersDAY: TDateTimeField;
    procedure ShowTotal;
  end;

implementation

{$R *.dfm}

procedure TOrderForm.ShowTotal;
var
  Total: Double;
begin
  Total := Orders.FieldByName('AMOUNT').AsFloat;
  Caption := FloatToStr(Total);
end;

end.
```

```dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  object Orders: TClientDataSet
    object OrdersPRICE: TFloatField
      FieldName = 'PRICE'
    end
    object OrdersDAY: TDateTimeField
      FieldName = 'DAY'
    end
  end
end
```

## Right

```pascal
unit OrderData;

interface

uses
  Vcl.Forms, Data.DB, Datasnap.DBClient, System.SysUtils;

type
  TOrderForm = class(TForm)
    Orders: TClientDataSet;
    OrdersPRICE: TFloatField;
    OrdersDAY: TDateTimeField;
    procedure ShowTotal;
  end;

implementation

{$R *.dfm}

procedure TOrderForm.ShowTotal;
var
  Total: Double;
begin
  Total := Orders.FieldByName('PRICE').AsFloat;
  Caption := FloatToStr(Total);
end;

end.
```

```dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  object Orders: TClientDataSet
    object OrdersPRICE: TFloatField
      FieldName = 'PRICE'
    end
    object OrdersDAY: TDateTimeField
      FieldName = 'DAY'
    end
  end
end
```
