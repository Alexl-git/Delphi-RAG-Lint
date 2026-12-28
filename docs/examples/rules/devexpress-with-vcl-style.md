---
rule: devexpress-with-vcl-style
scope: project
library: yes
no-compile: needs the DevExpress components
---

# devexpress-with-vcl-style

The buttons are drawn by the skin engine of DevExpress, everything else by the VCL style. Colours and borders do not match, and DevExpress says that the two are not compatible (docs.devexpress.com/VCL/405027).

Off by default: 4 findings in 24 sets of real source are too few to judge the rule (3 read, 3 right and worth a change).

## Wrong

```pascal Orders.dpr
program Orders;

uses
  Vcl.Forms,
  Vcl.Themes,
  OrderMain in 'OrderMain.pas' {OrderMain};

begin
  TStyleManager.TrySetStyle('Carbon');
  Application.Run;
end.
```

```pascal OrderMain.pas
unit OrderMain;

interface

uses
  Vcl.Forms, cxButtons;

type
  TOrderMain = class(TForm)
    PrintButton: TcxButton;
    procedure PrintButtonClick(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TOrderMain.PrintButtonClick(Sender: TObject);
begin
  Print;
end;

end.
```

```dfm
object OrderMain: TOrderMain
  ClientHeight = 120
  ClientWidth = 320
  object PrintButton: TcxButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Print'
    OnClick = PrintButtonClick
  end
end
```

## Right

```pascal Orders.dpr
program Orders;

uses
  Vcl.Forms,
  Vcl.Themes,
  OrderMain in 'OrderMain.pas' {OrderMain};

begin
  Application.Run;
end.
```

```pascal OrderMain.pas
unit OrderMain;

interface

uses
  Vcl.Forms, cxButtons;

type
  TOrderMain = class(TForm)
    PrintButton: TcxButton;
    procedure PrintButtonClick(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TOrderMain.PrintButtonClick(Sender: TObject);
begin
  Print;
end;

end.
```

```dfm
object OrderMain: TOrderMain
  ClientHeight = 120
  ClientWidth = 320
  object PrintButton: TcxButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Print'
    OnClick = PrintButtonClick
  end
end
```
