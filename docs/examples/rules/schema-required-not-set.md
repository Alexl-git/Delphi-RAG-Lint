---
rule: schema-required-not-set
scope: project
---

# schema-required-not-set

The column CODE must have a value and has no default. This insert fails every time.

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
    procedure Add(AID: Integer);
  end;

implementation

{$R *.dfm}

procedure TOrderModule.Add(AID: Integer);
begin
  Orders.SQL.Text := 'insert into ORDERS (ID) values (:ID)';
  Orders.ParamByName('ID').AsInteger := AID;
  Orders.ExecSQL;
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
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=ID, FIELD_KIND=1, FIELD_TYPE=8, NULL_FLAG=1
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CODE, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=10, NULL_FLAG=1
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
    procedure Add(AID: Integer; const ACode: string);
  end;

implementation

{$R *.dfm}

procedure TOrderModule.Add(AID: Integer; const ACode: string);
begin
  Orders.SQL.Text := 'insert into ORDERS (ID, CODE) values (:ID, :CODE)';
  Orders.ParamByName('ID').AsInteger := AID;
  Orders.ParamByName('CODE').AsString := ACode;
  Orders.ExecSQL;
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
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=ID, FIELD_KIND=1, FIELD_TYPE=8, NULL_FLAG=1
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CODE, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=10, NULL_FLAG=1
```
