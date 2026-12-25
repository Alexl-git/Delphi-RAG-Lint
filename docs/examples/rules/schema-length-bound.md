---
rule: schema-length-bound
scope: project
---

# schema-length-bound

The code cuts the text at 80 characters, but the column holds 40. A longer text still ends in a database error.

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
    procedure SetNote(const AText: string);
  end;

implementation

{$R *.dfm}

procedure TOrderModule.SetNote(const AText: string);
begin
  Orders.FieldByName('NOTE').AsString := Copy(AText, 1, 80);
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
    procedure SetNote(const AText: string);
  end;

implementation

{$R *.dfm}

procedure TOrderModule.SetNote(const AText: string);
begin
  Orders.FieldByName('NOTE').AsString := Copy(AText, 1, 40);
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
