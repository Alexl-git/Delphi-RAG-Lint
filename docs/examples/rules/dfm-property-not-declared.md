---
rule: dfm-property-not-declared
scope: project
library: yes
---

# dfm-property-not-declared

Somebody made a label of the edit field, in the code and in the form file, and left one line of the edit field behind. The program compiles, and the window fails with "Property MaxLength does not exist" when it is opened.

## Wrong

```pascal
unit CustomerForms;

interface

uses
  Vcl.Forms, Vcl.StdCtrls;

type
  TCustomerForm = class(TForm)
    NameLabel: TLabel;
  end;

implementation

{$R *.dfm}

end.
```

```dfm
object CustomerForm: TCustomerForm
  object NameLabel: TLabel
    Caption = 'Name'
    MaxLength = 30
  end
end
```

## Right

```pascal
unit CustomerForms;

interface

uses
  Vcl.Forms, Vcl.StdCtrls;

type
  TCustomerForm = class(TForm)
    NameLabel: TLabel;
  end;

implementation

{$R *.dfm}

end.
```

```dfm
object CustomerForm: TCustomerForm
  object NameLabel: TLabel
    Caption = 'Name'
  end
end
```
