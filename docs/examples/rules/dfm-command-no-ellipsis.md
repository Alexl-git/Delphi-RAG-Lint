---
rule: dfm-command-no-ellipsis
scope: project
library: yes
---

# dfm-command-no-ellipsis

The user wants to look first and does not dare to press Export, because nothing says that a file name comes next and that Cancel is still possible. The three dots say it.

Off by default: the finding is nearly always true (35 of 36 read), but it changes only how a menu looks.

## Wrong

```pascal
unit ExportForms;

interface

uses
  System.Classes, Vcl.Controls, Vcl.StdCtrls, Vcl.Forms, Vcl.Dialogs;

type
  TExportForm = class(TForm)
    SaveDialog: TSaveDialog;
    ExportButton: TButton;
    procedure ExportButtonClick(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TExportForm.ExportButtonClick(Sender: TObject);
begin
  if SaveDialog.Execute then
    ExportButton.Hint := SaveDialog.FileName;
end;

end.
```

```dfm
object ExportForm: TExportForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object ExportButton: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Export'
    OnClick = ExportButtonClick
  end
  object SaveDialog: TSaveDialog
    Left = 200
    Top = 8
  end
end
```

## Right

```pascal
unit ExportForms;

interface

uses
  System.Classes, Vcl.Controls, Vcl.StdCtrls, Vcl.Forms, Vcl.Dialogs;

type
  TExportForm = class(TForm)
    SaveDialog: TSaveDialog;
    ExportButton: TButton;
    procedure ExportButtonClick(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TExportForm.ExportButtonClick(Sender: TObject);
begin
  if SaveDialog.Execute then
    ExportButton.Hint := SaveDialog.FileName;
end;

end.
```

```dfm
object ExportForm: TExportForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object ExportButton: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Export...'
    OnClick = ExportButtonClick
  end
  object SaveDialog: TSaveDialog
    Left = 200
    Top = 8
  end
end
```
