---
rule: schema-precision-loss
scope: project
---

# schema-precision-loss

The column is a BIGINT. AsInteger keeps only 32 bits, so a large number comes back as another number.

## Wrong

```pascal Orders.Data.pas
unit Orders.Data;

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TOrderModule = class(TDataModule)
    Orders: TFDQuery;
  public
    function SerialOf: Int64;
  end;

implementation

{$R *.dfm}

function TOrderModule.SerialOf: Int64;
begin
  Result := Orders.FieldByName('SERIAL').AsInteger;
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
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=SERIAL, FIELD_KIND=1, FIELD_TYPE=16
```

## Right

```pascal Orders.Data.pas
unit Orders.Data;

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TOrderModule = class(TDataModule)
    Orders: TFDQuery;
  public
    function SerialOf: Int64;
  end;

implementation

{$R *.dfm}

function TOrderModule.SerialOf: Int64;
begin
  Result := Orders.FieldByName('SERIAL').AsLargeInt;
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
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=SERIAL, FIELD_KIND=1, FIELD_TYPE=16
```
