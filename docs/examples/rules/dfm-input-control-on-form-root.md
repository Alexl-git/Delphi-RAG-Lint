---
rule: dfm-input-control-on-form-root
scope: project
library: yes
---

# dfm-input-control-on-form-root

When the window grows, or a second group of fields is added, every control has to be moved by itself. On a panel they move together. The rule is a question of style and off by default.

## Wrong

```pascal
unit CustomerForms;

interface

uses
  Vcl.Forms, Vcl.StdCtrls;

type
  TCustomerForm = class(TForm)
    NameEdit: TEdit;
  public
    function CustomerName: string;
  end;

implementation

{$R *.dfm}

function TCustomerForm.CustomerName: string;
begin
  Result := NameEdit.Text;
end;

end.
```

```dfm
object CustomerForm: TCustomerForm
  object NameEdit: TEdit
    Left = 8
    Top = 8
  end
end
```

## Right

```pascal
unit CustomerForms;

interface

uses
  Vcl.ExtCtrls, Vcl.Forms, Vcl.StdCtrls;

type
  TCustomerForm = class(TForm)
    InputPanel: TPanel;
    NameEdit: TEdit;
  public
    function CustomerName: string;
  end;

implementation

{$R *.dfm}

function TCustomerForm.CustomerName: string;
begin
  Result := NameEdit.Text;
end;

end.
```

```dfm
object CustomerForm: TCustomerForm
  object InputPanel: TPanel
    Align = alTop
    object NameEdit: TEdit
      Left = 8
      Top = 8
    end
  end
end
```
