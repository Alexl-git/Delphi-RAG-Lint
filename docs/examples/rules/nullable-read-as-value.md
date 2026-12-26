---
rule: nullable-read-as-value
scope: project
---

# nullable-read-as-value

A NULL in the column is read as 0. A missing value and a real zero can no longer be told apart.

## Wrong

```pascal Orders.Data.pas
unit Orders.Data;

interface

uses
  System.Classes, Data.DB, FireDAC.Stan.Param, FireDAC.Comp.Client;

type
  TOrderModule = class(TDataModule)
    Orders: TFDQuery;
  public
    function Discount: Double;
  end;

implementation

{$R *.dfm}

function TOrderModule.Discount: Double;
begin
  Result := Orders.FieldByName('DISCOUNT').AsFloat;
end;

end.
```

```dfm Orders.Data.dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'select * from ORDERS')
  end
end
```

```text Repository.txt
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=DISCOUNT, FIELD_KIND=1, FIELD_TYPE=27
```

## Right

```pascal Orders.Data.pas
unit Orders.Data;

interface

uses
  System.Classes, Data.DB, FireDAC.Stan.Param, FireDAC.Comp.Client;

type
  TOrderModule = class(TDataModule)
    Orders: TFDQuery;
  public
    function Discount(ADefault: Double): Double;
  end;

implementation

{$R *.dfm}

function TOrderModule.Discount(ADefault: Double): Double;
begin
  Result := if Orders.FieldByName('DISCOUNT').IsNull then ADefault else Orders.FieldByName('DISCOUNT').AsFloat;
end;

end.
```

```dfm Orders.Data.dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'select * from ORDERS')
  end
end
```

```text Repository.txt
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=DISCOUNT, FIELD_KIND=1, FIELD_TYPE=27
```
