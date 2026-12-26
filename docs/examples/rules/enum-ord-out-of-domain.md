---
rule: enum-ord-out-of-domain
scope: project
---

# enum-ord-out-of-domain

The column holds the numbers 0 to 2. The 7 is accepted by the database, and the next program that reads the row makes a value of it that does not exist.

## Wrong

```pascal Orders.Data.pas
unit Orders.Data;

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TOrderState = (osOpen = 0, osShipped = 1, osPaid = 2);

  TOrderModule = class(TDataModule)
    Orders: TFDQuery;
  public
    procedure MarkPaid;
  end;

implementation

{$R *.dfm}

procedure TOrderModule.MarkPaid;
begin
  Orders.Edit;
  Orders.FieldByName('STATE').AsInteger := 7;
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
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=STATE, FIELD_KIND=1, ISENUM=1, ENUMTYPE=TOrderState
DL_ENUMVALUES: ENUMTYPE=TOrderState, EORDER=1, NAME=osOpen, ESTRING=Open, EVALUE=0
DL_ENUMVALUES: ENUMTYPE=TOrderState, EORDER=2, NAME=osShipped, ESTRING=Shipped, EVALUE=1
DL_ENUMVALUES: ENUMTYPE=TOrderState, EORDER=3, NAME=osPaid, ESTRING=Paid, EVALUE=2
```

## Right

```pascal Orders.Data.pas
unit Orders.Data;

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TOrderState = (osOpen = 0, osShipped = 1, osPaid = 2);

  TOrderModule = class(TDataModule)
    Orders: TFDQuery;
  public
    procedure MarkPaid;
  end;

implementation

{$R *.dfm}

procedure TOrderModule.MarkPaid;
begin
  Orders.Edit;
  Orders.FieldByName('STATE').AsInteger := Ord(osPaid);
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
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=STATE, FIELD_KIND=1, ISENUM=1, ENUMTYPE=TOrderState
DL_ENUMVALUES: ENUMTYPE=TOrderState, EORDER=1, NAME=osOpen, ESTRING=Open, EVALUE=0
DL_ENUMVALUES: ENUMTYPE=TOrderState, EORDER=2, NAME=osShipped, ESTRING=Shipped, EVALUE=1
DL_ENUMVALUES: ENUMTYPE=TOrderState, EORDER=3, NAME=osPaid, ESTRING=Paid, EVALUE=2
```
