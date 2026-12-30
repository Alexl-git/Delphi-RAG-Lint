---
rule: schema-computed-column-written
scope: project
---

# schema-computed-column-written

The database computes the column from others and accepts no value for it. The statement fails with "attempted update of read-only column".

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
    procedure DoubleOrder;
  end;

implementation

{$R *.dfm}

procedure TOrderModule.DoubleOrder;
begin
  Orders.Edit;
  Orders.FieldByName('TOTAL').AsFloat := Orders.FieldByName('QTY').AsInteger * 2;
  Orders.Post;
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
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=QTY, FIELD_KIND=1, FIELD_TYPE=8
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=TOTAL, FIELD_KIND=1, FIELD_TYPE=27, COMPUTED_SOURCE=(QTY * PRICE)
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
    procedure DoubleOrder;
  end;

implementation

{$R *.dfm}

procedure TOrderModule.DoubleOrder;
begin
  Orders.Edit;
  Orders.FieldByName('QTY').AsInteger := Orders.FieldByName('QTY').AsInteger * 2;
  Orders.Post;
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
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=QTY, FIELD_KIND=1, FIELD_TYPE=8
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=TOTAL, FIELD_KIND=1, FIELD_TYPE=27, COMPUTED_SOURCE=(QTY * PRICE)
```
