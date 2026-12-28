---
rule: date-order-fixed-on-screen
scope: project
---

# date-order-fixed-on-screen

In London the user reads 03/04/2027 as the third of April. The program meant the fourth of March. The format ddddd is the short date of Windows.

## Wrong

```pascal Orders.Form.pas
unit Orders.Form;

interface

uses
  System.Classes, System.SysUtils, Vcl.Forms, Vcl.StdCtrls;

type
  TOrderForm = class(TForm)
    DateLabel: TLabel;
  public
    procedure ShowDate(ADate: TDateTime);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.ShowDate(ADate: TDateTime);
begin
  DateLabel.Caption := FormatDateTime('mm/dd/yyyy', ADate);
end;

end.
```

```dfm Orders.Form.dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  Position = poScreenCenter
  object DateLabel: TLabel
    Left = 8
    Top = 8
    Width = 60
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
    DateLabel: TLabel;
  public
    procedure ShowDate(ADate: TDateTime);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.ShowDate(ADate: TDateTime);
begin
  DateLabel.Caption := FormatDateTime('ddddd', ADate);
end;

end.
```

```dfm Orders.Form.dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  Position = poScreenCenter
  object DateLabel: TLabel
    Left = 8
    Top = 8
    Width = 60
    Height = 13
  end
end
```
