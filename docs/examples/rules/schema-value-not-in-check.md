---
rule: schema-value-not-in-check
scope: project
---

# schema-value-not-in-check

The CHECK of the column allows other values. The compiler cannot know that; the database refuses the row, and only when a user saves it.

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
    procedure CloseOrder;
  end;

implementation

{$R *.dfm}

procedure TOrderModule.CloseOrder;
begin
  Orders.Edit;
  Orders.FieldByName('STATE').AsString := 'Closed';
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
DL_DOMAINS: DOMAIN_NAME=D_STATE, FIELD_TYPE=37, CHAR_LENGTH=6, CHECK_SOURCE=CHECK (VALUE = 'O' OR VALUE = 'C')
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=STATE, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=6, DOMAIN_NAME=D_STATE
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
    procedure CloseOrder;
  end;

implementation

{$R *.dfm}

procedure TOrderModule.CloseOrder;
begin
  Orders.Edit;
  Orders.FieldByName('STATE').AsString := 'C';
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
DL_DOMAINS: DOMAIN_NAME=D_STATE, FIELD_TYPE=37, CHAR_LENGTH=6, CHECK_SOURCE=CHECK (VALUE = 'O' OR VALUE = 'C')
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=STATE, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=6, DOMAIN_NAME=D_STATE
```
