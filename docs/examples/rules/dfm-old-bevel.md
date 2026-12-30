---
rule: dfm-old-bevel
scope: project
library: yes
---

# dfm-old-bevel

Nobody chose this border. A new panel is raised by default, the form does not say so, and the form looks like Windows 95 beside the flat controls of today.

Off by default: a border is a matter of taste. In six sets of real source 35 findings were read; all of them have the border, and for 33 a flat look would be better. The two others mark a sample of a colour or font on purpose.

## Wrong

```pascal Orders.Form.pas
unit Orders.Form;

interface

uses
  System.Classes, Vcl.Controls, Vcl.ExtCtrls, Vcl.Forms;

type
  TOrdersForm = class(TForm)
    ButtonPanel: TPanel;
  end;

implementation

{$R *.dfm}

end.
```

```dfm Orders.Form.dfm
object OrdersForm: TOrdersForm
  Caption = 'Orders'
  object ButtonPanel: TPanel
    Align = alBottom
    Height = 41
  end
end
```

## Right

```pascal Orders.Form.pas
unit Orders.Form;

interface

uses
  System.Classes, Vcl.Controls, Vcl.ExtCtrls, Vcl.Forms;

type
  TOrdersForm = class(TForm)
    ButtonPanel: TPanel;
  end;

implementation

{$R *.dfm}

end.
```

```dfm Orders.Form.dfm
object OrdersForm: TOrdersForm
  Caption = 'Orders'
  object ButtonPanel: TPanel
    Align = alBottom
    BevelOuter = bvNone
    Height = 41
  end
end
```
