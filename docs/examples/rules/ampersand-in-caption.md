---
rule: ampersand-in-caption
scope: project
---

# ampersand-in-caption

The file is called "R&D.txt" and the label shows "RD.txt" with a line under the D.

Off by default: 31 findings in 25 sets of real source; 28 were read, all true, but only 17 worth a change: the others show the name for a moment.

## Wrong

```pascal Orders.Form.pas
unit Orders.Form;

interface

uses
  System.Classes, System.SysUtils, Vcl.Forms, Vcl.StdCtrls;

type
  TOrderForm = class(TForm)
    FileLabel: TLabel;
  public
    procedure ShowFile(const AFileName: string);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.ShowFile(const AFileName: string);
begin
  FileLabel.Caption := ExtractFileName(AFileName);
end;

end.
```

```dfm Orders.Form.dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  Position = poScreenCenter
  object FileLabel: TLabel
    Left = 8
    Top = 8
    Width = 200
    Height = 13
  end
end
```

## Right

```pascal Orders.Form.pas
unit Orders.Form;

interface

uses
  System.Classes, System.SysUtils, Vcl.Forms, Vcl.StdCtrls;

type
  TOrderForm = class(TForm)
    FileLabel: TLabel;
  public
    procedure ShowFile(const AFileName: string);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.ShowFile(const AFileName: string);
begin
  FileLabel.Caption := ExtractFileName(AFileName);
end;

end.
```

```dfm Orders.Form.dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  Position = poScreenCenter
  object FileLabel: TLabel
    Left = 8
    Top = 8
    Width = 200
    Height = 13
    ShowAccelChar = False
  end
end
```
