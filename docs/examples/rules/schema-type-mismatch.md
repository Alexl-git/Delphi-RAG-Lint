---
rule: schema-type-mismatch
scope: project
---

# schema-type-mismatch

The column holds text. AsInteger converts it, and raises an exception at the first order code with a letter in it.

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
    function CodeOf: Integer;
  end;

implementation

{$R *.dfm}

function TOrderModule.CodeOf: Integer;
begin
  Result := Orders.FieldByName('CODE').AsInteger;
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
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CODE, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=10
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
    function CodeOf: string;
  end;

implementation

{$R *.dfm}

function TOrderModule.CodeOf: string;
begin
  Result := Orders.FieldByName('CODE').AsString;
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
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CODE, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=10
```
