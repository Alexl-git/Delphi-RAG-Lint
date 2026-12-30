---
rule: schema-search-without-index
scope: project
---

# schema-search-without-index

No index of the table starts with the column, so the database reads every row to find a few. With a small test database nobody notices.

## Wrong

```pascal Orders.Data.pas
unit Orders.Data;

interface

uses
  System.Classes, FireDAC.Comp.Client;

type
  TOrderModule = class(TDataModule)
    Orders: TFDQuery;
  public
    procedure ShowOrders;
  end;

implementation

{$R *.dfm}

procedure TOrderModule.ShowOrders;
begin
  Orders.SQL.Text := 'select ID from ORDERS where SHIP_NAME = :NAME';
  Orders.Open;
end;

end.
```

```dfm Orders.Data.dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
  end
end
```

```text Repository.txt
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=ID, FIELD_KIND=1, FIELD_TYPE=16
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CUSTOMER_ID, FIELD_KIND=1, FIELD_TYPE=16
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=SHIP_NAME, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=60
DL_TABLES_INFO: TABLE_NAME=ORDERS, RELATION_KIND=PERSISTENT
DL_INDICES: INDEX_NAME=IX_ORDERS_CUSTOMER, TABLE_NAME=ORDERS
DL_INDEX_SEGMENTS: INDEX_NAME=IX_ORDERS_CUSTOMER, POSITION=0, COLUMN_NAME=CUSTOMER_ID
```

## Right

```pascal Orders.Data.pas
unit Orders.Data;

interface

uses
  System.Classes, FireDAC.Comp.Client;

type
  TOrderModule = class(TDataModule)
    Orders: TFDQuery;
  public
    procedure ShowOrders;
  end;

implementation

{$R *.dfm}

procedure TOrderModule.ShowOrders;
begin
  Orders.SQL.Text := 'select ID from ORDERS where CUSTOMER_ID = :CUSTOMER and SHIP_NAME = :NAME';
  Orders.Open;
end;

end.
```

```dfm Orders.Data.dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
  end
end
```

```text Repository.txt
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=ID, FIELD_KIND=1, FIELD_TYPE=16
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CUSTOMER_ID, FIELD_KIND=1, FIELD_TYPE=16
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=SHIP_NAME, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=60
DL_TABLES_INFO: TABLE_NAME=ORDERS, RELATION_KIND=PERSISTENT
DL_INDICES: INDEX_NAME=IX_ORDERS_CUSTOMER, TABLE_NAME=ORDERS
DL_INDEX_SEGMENTS: INDEX_NAME=IX_ORDERS_CUSTOMER, POSITION=0, COLUMN_NAME=CUSTOMER_ID
```
