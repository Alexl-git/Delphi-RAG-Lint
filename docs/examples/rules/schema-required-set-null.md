---
rule: schema-required-set-null
scope: project
---

# schema-required-set-null

The column is NOT NULL, and no default, trigger or generator fills it. Post fails with a validation error for the column.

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
    procedure ReleaseOrder;
  end;

implementation

{$R *.dfm}

procedure TOrderModule.ReleaseOrder;
begin
  Orders.Edit;
  Orders.FieldByName('CUSTOMER').Clear;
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
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CUSTOMER, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=20, NULL_FLAG=1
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
    procedure ReleaseOrder;
  end;

implementation

{$R *.dfm}

procedure TOrderModule.ReleaseOrder;
begin
  Orders.Edit;
  Orders.FieldByName('CUSTOMER').AsString := 'NOBODY';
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
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CUSTOMER, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=20, NULL_FLAG=1
```
