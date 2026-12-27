---
rule: dfm-class-not-component
scope: project
library: yes
---

# dfm-class-not-component

TOrderList was a component once, and the form file still creates it. A form file can create components only, so the program compiles, and the window does not open.

## Wrong

```pascal
unit OrderForms;

interface

uses
  System.Classes, Vcl.Forms;

type
  TOrderList = class(TPersistent)
  private
    FTitle: string;
  published
    property Title: string read FTitle write FTitle;
  end;

  TOrderForm = class(TForm)
    OrderList: TOrderList;
    procedure FormCreate(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.FormCreate(Sender: TObject);
begin
  Caption:= OrderList.Title;
end;

end.
```

```dfm
object OrderForm: TOrderForm
  ClientHeight = 300
  ClientWidth = 400
  OnCreate = FormCreate
  object OrderList: TOrderList
    Title = 'Open orders'
  end
end
```

## Right

```pascal
unit OrderForms;

interface

uses
  System.Classes, Vcl.Forms;

type
  TOrderList = class(TComponent)
  private
    FTitle: string;
  published
    property Title: string read FTitle write FTitle;
  end;

  TOrderForm = class(TForm)
    OrderList: TOrderList;
    procedure FormCreate(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.FormCreate(Sender: TObject);
begin
  Caption:= OrderList.Title;
end;

end.
```

```dfm
object OrderForm: TOrderForm
  ClientHeight = 300
  ClientWidth = 400
  OnCreate = FormCreate
  object OrderList: TOrderList
    Title = 'Open orders'
  end
end
```
