---
rule: schema-unknown-column
scope: project
---

# schema-unknown-column

The table has no column of this name. FieldByName raises an exception, but only when a user gets to this place.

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
    function NoteOf: string;
  end;

implementation

{$R *.dfm}

function TOrderModule.NoteOf: string;
begin
  Result := Orders.FieldByName('NOTES').AsString;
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
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=NOTE, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=40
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
    function NoteOf: string;
  end;

implementation

{$R *.dfm}

function TOrderModule.NoteOf: string;
begin
  Result := Orders.FieldByName('NOTE').AsString;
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
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=NOTE, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=40
```
