---
rule: dataset-loop-without-disablecontrols
scope: project
library: yes
---

# dataset-loop-without-disablecontrols

The grid shows the dataset. Each Next moves its row and draws it, so the loop takes many times longer than the work in it, and the user sees the rows run by.

## Wrong

```pascal
unit OrderList;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Data.DB, Datasnap.DBClient, Vcl.Grids, Vcl.DBGrids;

type
  TOrderListForm = class(TForm)
    Orders: TClientDataSet;
    OrdersSource: TDataSource;
    OrdersGrid: TDBGrid;
  public
    function OrderCount: Integer;
  end;

implementation

{$R *.dfm}

function TOrderListForm.OrderCount: Integer;
begin
  Result := 0;
  Orders.First;
  while not Orders.Eof do
  begin
    Inc(Result);
    Orders.Next;
  end;
end;

end.
```

```dfm
object OrderListForm: TOrderListForm
  Caption = 'Orders'
  object OrdersGrid: TDBGrid
    DataSource = OrdersSource
  end
  object Orders: TClientDataSet
  end
  object OrdersSource: TDataSource
    DataSet = Orders
  end
end
```

## Right

```pascal
unit OrderList;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Data.DB, Datasnap.DBClient, Vcl.Grids, Vcl.DBGrids;

type
  TOrderListForm = class(TForm)
    Orders: TClientDataSet;
    OrdersSource: TDataSource;
    OrdersGrid: TDBGrid;
  public
    function OrderCount: Integer;
  end;

implementation

{$R *.dfm}

function TOrderListForm.OrderCount: Integer;
begin
  Result := 0;
  Orders.DisableControls;
  try
    Orders.First;
    while not Orders.Eof do
    begin
      Inc(Result);
      Orders.Next;
    end;
  finally
    Orders.EnableControls;
  end;
end;

end.
```

```dfm
object OrderListForm: TOrderListForm
  Caption = 'Orders'
  object OrdersGrid: TDBGrid
    DataSource = OrdersSource
  end
  object Orders: TClientDataSet
  end
  object OrdersSource: TDataSource
    DataSet = Orders
  end
end
```
