---
rule: schema-maxlen-drift
scope: project
also: schema-length-bound
---

# schema-maxlen-drift

Somebody made the column shorter, the constant stayed. Every check with it lets texts through that the database refuses.

## Wrong

```pascal Orders.Data.pas
unit Orders.Data;

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

const
  ORDERS_NOTE_MAXLEN = 80;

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
  Orders.FieldByName('NOTE').AsString := Copy(AText, 1, ORDERS_NOTE_MAXLEN);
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

const
  ORDERS_NOTE_MAXLEN = 40;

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
  Orders.FieldByName('NOTE').AsString := Copy(AText, 1, ORDERS_NOTE_MAXLEN);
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
