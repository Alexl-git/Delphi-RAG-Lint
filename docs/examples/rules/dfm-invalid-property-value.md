---
rule: dfm-invalid-property-value
scope: project
library: yes
---

# dfm-invalid-property-value

The form file was changed by hand, and Align got a value that TAlign does not have. The compiler does not check form files. The window fails with "Invalid property value" when it is opened.

## Wrong

```pascal
unit SearchForms;

interface

uses
  Vcl.Forms, Vcl.StdCtrls;

type
  TSearchForm = class(TForm)
    TitleLabel: TLabel;
  end;

implementation

{$R *.dfm}

end.
```

```dfm
object SearchForm: TSearchForm
  ClientHeight = 300
  ClientWidth = 400
  object TitleLabel: TLabel
    Caption = 'Search'
    Align = alUpper
  end
end
```

## Right

```pascal
unit SearchForms;

interface

uses
  Vcl.Forms, Vcl.StdCtrls;

type
  TSearchForm = class(TForm)
    TitleLabel: TLabel;
  end;

implementation

{$R *.dfm}

end.
```

```dfm
object SearchForm: TSearchForm
  ClientHeight = 300
  ClientWidth = 400
  object TitleLabel: TLabel
    Caption = 'Search'
    Align = alTop
  end
end
```
