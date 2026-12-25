---
rule: db-component-on-form
---

# db-component-on-form

The query lives and dies with this window. The next window needs the same data and gets a copy of the query, and a test of the data needs a window.

## Wrong

```pascal
unit OrderForms;

interface

uses
  System.Classes, Vcl.Forms, FireDAC.Comp.Client;

type
  TOrderForm = class(TForm)
    Orders: TFDQuery;
  public
    procedure OpenOrders;
  end;

implementation

{$R *.dfm}

procedure TOrderForm.OpenOrders;
begin
  Orders.Open;
end;

end.
```

```dfm
object OrderForm: TOrderForm
  object Orders: TFDQuery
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
  object Orders: TFDQuery
  end
end
```
