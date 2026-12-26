---
rule: dataset-active-in-form
---

# dataset-active-in-form

The designer opened the query to see the columns and the form was saved like that. Now every start of the program reads the table while the form is created: on a machine without the database the form does not open at all, and nothing in the code shows why.

## Wrong

```dfm
object OrderModule: TOrderModule
  object Connection: TFDConnection
    Connected = True
  end
  object Orders: TFDQuery
    Active = True
    Connection = Connection
    SQL.Strings = (
      'select ID, CUSTOMER from ORDERS')
  end
end
```

## Right

```pascal
unit OrderData;

interface

uses
  System.Classes, FireDAC.Comp.Client;

type
  TOrderModule = class(TDataModule)
    Connection: TFDConnection;
    Orders: TFDQuery;
  public
    procedure OpenOrders;
  end;

implementation

{$R *.dfm}

procedure TOrderModule.OpenOrders;
begin
  Orders.Open;
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Connection: TFDConnection
  end
  object Orders: TFDQuery
    Connection = Connection
    SQL.Strings = (
      'select ID, CUSTOMER from ORDERS')
  end
end
```
