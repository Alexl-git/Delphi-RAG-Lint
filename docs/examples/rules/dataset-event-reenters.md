---
rule: dataset-event-reenters
scope: project
library: yes
---

# dataset-event-reenters

Post fires AfterPost, and the handler posts again. The program stops with a stack overflow, or the record is saved many times. Set the value in BeforePost, before the record is written.

## Wrong

```pascal
unit OrderData;

interface

uses
  System.Classes, Vcl.Forms, Data.DB, Datasnap.DBClient;

type
  TOrderForm = class(TForm)
    Orders: TClientDataSet;
    procedure OrdersAfterPost(DataSet: TDataSet);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.OrdersAfterPost(DataSet: TDataSet);
begin
  DataSet.Edit;
  DataSet.FieldByName('STATE').AsString := 'saved';
  DataSet.Post;
end;

end.
```

```dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  object Orders: TClientDataSet
    AfterPost = OrdersAfterPost
  end
end
```

## Right

```pascal
unit OrderData;

interface

uses
  System.Classes, Vcl.Forms, Data.DB, Datasnap.DBClient;

type
  TOrderForm = class(TForm)
    Orders: TClientDataSet;
    procedure OrdersBeforePost(DataSet: TDataSet);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.OrdersBeforePost(DataSet: TDataSet);
begin
  DataSet.FieldByName('STATE').AsString := 'saved';
end;

end.
```

```dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  object Orders: TClientDataSet
    BeforePost = OrdersBeforePost
  end
end
```
