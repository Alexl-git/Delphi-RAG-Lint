# Rule examples: visual

All groups: [Rule examples](Rule-Examples).

## ampersand-in-caption

A caption takes a file name or a name from the database and swallows its ampersand: R&D reads RD; lint-all only

The file is called "R&D.txt" and the label shows "RD.txt" with a line under the D.  Off by default: 31 findings in 25 sets of real source; 28 were read, all true, but only 17 worth a change: the others show the name for a moment.

Default: OFF, hint.

**Wrong**

```pascal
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

```dfm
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

**Right**

```pascal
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

```dfm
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

## colour-fixed-in-code

Code gives a control black, white or grey where a system colour fits, or a real background colour without a text colour: a dark style or a high-contrast theme makes the text unreadable

In a dark style the background stays yellow and the text turns white. Where one colour is set, the other belongs beside it.

Default: OFF, hint. The code uses `System.Types, Vcl.Controls, Vcl.Graphics, Vcl.Forms, Vcl.StdCtrls`.

**Wrong**

```pascal
type
  TOrderForm = class(TForm)
    NameEdit: TEdit;
    procedure ShowRequired;
  end;

procedure TOrderForm.ShowRequired;
begin
  NameEdit.Color:= clYellow;
end;
```

**Right**

```pascal
type
  TOrderForm = class(TForm)
    NameEdit: TEdit;
    procedure ShowRequired;
  end;

procedure TOrderForm.ShowRequired;
begin
  NameEdit.Color:= clYellow;
  NameEdit.Font.Color:= clBlack;
end;
```

## date-order-fixed-on-screen

The screen shows day and month in a fixed order, whatever the country setting says; lint-all only

In London the user reads 03/04/2027 as the third of April. The program meant the fourth of March. The format ddddd is the short date of Windows.

Default: ON, hint.

**Wrong**

```pascal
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

```dfm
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

**Right**

```pascal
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

```dfm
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

## devexpress-with-vcl-style

A program with DevExpress controls sets a VCL style; the vendor calls the two not compatible; lint-all only

The buttons are drawn by the skin engine of DevExpress, everything else by the VCL style. Colours and borders do not match, and DevExpress says that the two are not compatible (docs.devexpress.com/VCL/405027).  Off by default: 4 findings in 24 sets of real source are too few to judge the rule (3 read, 3 right and worth a change).

Default: OFF, hint.

**Wrong**

```pascal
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

```pascal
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

**Right**

```pascal
program Orders;

uses
  Vcl.Forms,
  Vcl.Themes,
  OrderMain in 'OrderMain.pas' {OrderMain};

begin
  Application.Run;
end.
```

```pascal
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

## dfm-accelerator-twice

Two controls in different containers of a form, or in a form and its ancestor or frame, answer to the same Alt key; siblings are reported by dfm-conflicting-accelerator; lint-all only

Alt+S reaches one of the two buttons. The user who wants to send saves instead, and nothing tells him.

Default: ON, hint.

**Wrong**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object HeaderPanel: TPanel
    Left = 0
    Top = 0
    Width = 320
    Height = 41
    object SaveButton: TButton
      Left = 8
      Top = 8
      Width = 75
      Height = 25
      Caption = '&Save'
      OnClick = SaveButtonClick
    end
  end
  object FooterPanel: TPanel
    Left = 0
    Top = 48
    Width = 320
    Height = 41
    object SendButton: TButton
      Left = 8
      Top = 8
      Width = 75
      Height = 25
      Caption = '&Send'
      OnClick = SendButtonClick
    end
  end
end
```

**Right**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object HeaderPanel: TPanel
    Left = 0
    Top = 0
    Width = 320
    Height = 41
    object SaveButton: TButton
      Left = 8
      Top = 8
      Width = 75
      Height = 25
      Caption = '&Save'
      OnClick = SaveButtonClick
    end
  end
  object FooterPanel: TPanel
    Left = 0
    Top = 48
    Width = 320
    Height = 41
    object SendButton: TButton
      Left = 8
      Top = 8
      Width = 75
      Height = 25
      Caption = 'Se&nd'
      OnClick = SendButtonClick
    end
  end
end
```

## dfm-access-key-missing

Most controls of a form can be reached with Alt and a letter, a few cannot: one finding per form; lint-all only

Four buttons answer to Alt and a letter. The fifth was added later, and who works without the mouse cannot reach it as fast.  On by default. In 25 sets of real source 35 findings; 35 were read, 33 of them were right and worth a change.

Default: ON, hint.

**Wrong**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  object AddButton: TButton
    Left = 8
    Top = 8
    Width = 70
    Height = 25
    Caption = '&Add'
    OnClick = AddButtonClick
  end
  object EditButton: TButton
    Left = 84
    Top = 8
    Width = 70
    Height = 25
    Caption = '&Edit'
    OnClick = EditButtonClick
  end
  object FindButton: TButton
    Left = 160
    Top = 8
    Width = 70
    Height = 25
    Caption = '&Find'
    OnClick = FindButtonClick
  end
  object NextButton: TButton
    Left = 236
    Top = 8
    Width = 70
    Height = 25
    Caption = '&Next'
    OnClick = NextButtonClick
  end
  object PrintButton: TButton
    Left = 8
    Top = 40
    Width = 70
    Height = 25
    Caption = 'Print'
    OnClick = PrintButtonClick
  end
end
```

**Right**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  object AddButton: TButton
    Left = 8
    Top = 8
    Width = 70
    Height = 25
    Caption = '&Add'
    OnClick = AddButtonClick
  end
  object EditButton: TButton
    Left = 84
    Top = 8
    Width = 70
    Height = 25
    Caption = '&Edit'
    OnClick = EditButtonClick
  end
  object FindButton: TButton
    Left = 160
    Top = 8
    Width = 70
    Height = 25
    Caption = '&Find'
    OnClick = FindButtonClick
  end
  object NextButton: TButton
    Left = 236
    Top = 8
    Width = 70
    Height = 25
    Caption = '&Next'
    OnClick = NextButtonClick
  end
  object PrintButton: TButton
    Left = 8
    Top = 40
    Width = 70
    Height = 25
    Caption = '&Print'
    OnClick = PrintButtonClick
  end
end
```

## dfm-button-heights

Buttons beside each other in the button row of a dialog have different heights; lint-all only

Two buttons of one row have different heights. It looks like a mistake, and it is one: a button was copied from another form.  Off by default: 2 findings in 24 sets of real source are too few to judge the rule (2 read, 2 right and worth a change).

Default: OFF, hint.

**Wrong**

```dfm
object RenameDialog: TRenameDialog
  BorderStyle = bsDialog
  ClientHeight = 120
  ClientWidth = 320
  object OkButton: TButton
    Left = 152
    Top = 80
    Width = 75
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
  end
  object CancelButton: TButton
    Left = 233
    Top = 80
    Width = 75
    Height = 33
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
  end
end
```

**Right**

```dfm
object RenameDialog: TRenameDialog
  BorderStyle = bsDialog
  ClientHeight = 120
  ClientWidth = 320
  object OkButton: TButton
    Left = 152
    Top = 80
    Width = 75
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
  end
  object CancelButton: TButton
    Left = 233
    Top = 80
    Width = 75
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
  end
end
```

## dfm-button-order

The buttons of a dialog are not in the order of Windows: OK, Cancel, Apply, Help; lint-all only

In the dialogs of Windows OK stands left of Cancel. Who works with the mouse does not read the captions every time, and presses the wrong button here.  Off by default: of 24 findings read in real source 2 were right and worth a change. All 24 put Cancel left of OK, but 22 of them come from related programs that do so nearly everywhere.

Default: OFF, hint.

**Wrong**

```dfm
object RenameDialog: TRenameDialog
  BorderStyle = bsDialog
  ClientHeight = 120
  ClientWidth = 320
  object CancelButton: TButton
    Left = 152
    Top = 80
    Width = 75
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
  end
  object OkButton: TButton
    Left = 233
    Top = 80
    Width = 75
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
  end
end
```

**Right**

```dfm
object RenameDialog: TRenameDialog
  BorderStyle = bsDialog
  ClientHeight = 120
  ClientWidth = 320
  object OkButton: TButton
    Left = 152
    Top = 80
    Width = 75
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
  end
  object CancelButton: TButton
    Left = 233
    Top = 80
    Width = 75
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
  end
end
```

## dfm-button-wrong-result

A button says Cancel and closes the dialog with OK, or the reverse; lint-all only

The user presses Cancel, and the dialog answers OK: what he wanted to throw away is saved. It happens when a button is copied and only its text is changed.  Off by default: no finding in 25 sets of real source, so there is nothing to judge the rule by.

Default: OFF, warning.

**Wrong**

```pascal
unit Orders.Dialog;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TOrderDialog = class(TForm)
    CancelButton: TButton;
    OkButton: TButton;
  end;

implementation

{$R *.dfm}

end.
```

```dfm
object OrderDialog: TOrderDialog
  BorderStyle = bsDialog
  Caption = 'Order'
  Position = poScreenCenter
  object CancelButton: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 1
  end
  object OkButton: TButton
    Left = 88
    Top = 8
    Width = 75
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 1
  end
end
```

**Right**

```pascal
unit Orders.Dialog;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TOrderDialog = class(TForm)
    CancelButton: TButton;
    OkButton: TButton;
  end;

implementation

{$R *.dfm}

end.
```

```dfm
object OrderDialog: TOrderDialog
  BorderStyle = bsDialog
  Caption = 'Order'
  Position = poScreenCenter
  object CancelButton: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
  end
  object OkButton: TButton
    Left = 88
    Top = 8
    Width = 75
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 1
  end
end
```

## dfm-caption-cut

The caption of a button, check box, radio button or group box is wider than the control allows, or the title of a grid column is wider than the column; lint-all only

A button draws its caption in the middle, so a caption that is too long loses its first and its last letters. It often happens after a new font or a translation.

Default: OFF, hint.

**Wrong**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object SendButton: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Send order confirmation'
    TabOrder = 0
    OnClick = SendButtonClick
  end
end
```

**Right**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object SendButton: TButton
    Left = 8
    Top = 8
    Width = 150
    Height = 25
    Caption = 'Send order confirmation'
    TabOrder = 0
    OnClick = SendButtonClick
  end
end
```

## dfm-colour-fixed

A form stores black, white or grey where a system colour fits (clWindow, clBtnFace, clWindowText): one finding per form with the first places; lint-all only

The edit stays white when Windows uses a dark or a high-contrast theme, and the text in it, which follows the theme, turns white too.

Default: OFF, hint.

**Wrong**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object NameEdit: TEdit
    Left = 8
    Top = 8
    Width = 121
    Height = 21
    Color = clWhite
    OnChange = NameEditChange
  end
end
```

**Right**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object NameEdit: TEdit
    Left = 8
    Top = 8
    Width = 121
    Height = 21
    Color = clWindow
    OnChange = NameEditChange
  end
end
```

## dfm-colour-half-pair

A control has a fixed background and a text colour that follows Windows, the style or the skin, or the reverse: in a dark style the text cannot be read; one finding per form; lint-all only

The edit stays yellow in a dark style, skin or high-contrast theme, but its text turns white: white on yellow cannot be read. Set both colours, or neither.

Default: ON, hint.

**Wrong**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object NameEdit: TEdit
    Left = 8
    Top = 8
    Width = 121
    Height = 21
    Color = clYellow
    OnChange = NameEditChange
  end
end
```

**Right**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object NameEdit: TEdit
    Left = 8
    Top = 8
    Width = 121
    Height = 21
    Color = clYellow
    Font.Color = clBlack
    Font.Height = -11
    Font.Name = 'Tahoma'
    ParentFont = False
    OnChange = NameEditChange
  end
end
```

## dfm-colour-ignored-by-style

The program sets a VCL style and a control has a colour that the style never shows, because StyleElements holds seClient or seFont; one finding per form; lint-all only

The style draws the edit in its own colours: nobody sees the yellow, and the hint it should give is lost. Take seClient and seFont out of StyleElements and set both colours.

Default: OFF, hint.

**Wrong**

```pascal
program Demo;

uses
  Vcl.Forms,
  Vcl.Themes,
  Vcl.Styles,
  Orders in 'Orders.pas' {OrderForm};

begin
  TStyleManager.TrySetStyle('Windows Modern Dark');
  Application.CreateForm(TOrderForm, OrderForm);
  Application.Run;
end.
```

```pascal
unit Orders;

interface

uses
  Vcl.Forms, Vcl.StdCtrls;

type
  TOrderForm = class(TForm)
    NameEdit: TEdit;
    procedure NameEditChange(Sender: TObject);
  end;

var
  OrderForm: TOrderForm;

implementation

{$R *.dfm}

procedure TOrderForm.NameEditChange(Sender: TObject);
begin
  Caption := NameEdit.Text;
end;

end.
```

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object NameEdit: TEdit
    Left = 8
    Top = 8
    Width = 121
    Height = 21
    Color = clYellow
    OnChange = NameEditChange
  end
end
```

```text
<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
  <PropertyGroup>
    <MainSource>Demo.dpr</MainSource>
    <Custom_Styles>&quot;Windows Modern Dark|VCLSTYLE|$(BDSCOMMONDIR)\Styles\WindowsModernDark.vsf&quot;</Custom_Styles>
  </PropertyGroup>
  <ItemGroup>
    <DCCReference Include="Orders.pas"><Form>OrderForm</Form></DCCReference>
  </ItemGroup>
</Project>
```

**Right**

```pascal
program Demo;

uses
  Vcl.Forms,
  Vcl.Themes,
  Vcl.Styles,
  Orders in 'Orders.pas' {OrderForm};

begin
  TStyleManager.TrySetStyle('Windows Modern Dark');
  Application.CreateForm(TOrderForm, OrderForm);
  Application.Run;
end.
```

```pascal
unit Orders;

interface

uses
  Vcl.Forms, Vcl.StdCtrls;

type
  TOrderForm = class(TForm)
    NameEdit: TEdit;
    procedure NameEditChange(Sender: TObject);
  end;

var
  OrderForm: TOrderForm;

implementation

{$R *.dfm}

procedure TOrderForm.NameEditChange(Sender: TObject);
begin
  Caption := NameEdit.Text;
end;

end.
```

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object NameEdit: TEdit
    Left = 8
    Top = 8
    Width = 121
    Height = 21
    Color = clYellow
    Font.Color = clBlack
    Font.Height = -11
    Font.Name = 'Tahoma'
    ParentFont = False
    StyleElements = [seBorder]
    OnChange = NameEditChange
  end
end
```

```text
<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
  <PropertyGroup>
    <MainSource>Demo.dpr</MainSource>
    <Custom_Styles>&quot;Windows Modern Dark|VCLSTYLE|$(BDSCOMMONDIR)\Styles\WindowsModernDark.vsf&quot;</Custom_Styles>
  </PropertyGroup>
  <ItemGroup>
    <DCCReference Include="Orders.pas"><Form>OrderForm</Form></DCCReference>
  </ItemGroup>
</Project>
```

## dfm-colour-pair-mixed

A control has the background of one pair of system colours and the text colour of another, for example clHighlight without clHighlightText; one finding per form; lint-all only

Windows promises contrast only inside a pair. In another theme the normal text colour on the selection colour can be hard to read.

Default: OFF, hint.

**Wrong**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object SelectedPanel: TPanel
    Left = 8
    Top = 8
    Width = 121
    Height = 21
    Caption = 'Selected'
    Color = clHighlight
    ParentBackground = False
  end
end
```

**Right**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object SelectedPanel: TPanel
    Left = 8
    Top = 8
    Width = 121
    Height = 21
    Caption = 'Selected'
    Color = clHighlight
    Font.Color = clHighlightText
    Font.Height = -11
    Font.Name = 'Tahoma'
    ParentBackground = False
    ParentFont = False
  end
end
```

## dfm-command-no-ellipsis

A command starts by asking for a file, colour or printer, and its caption has no ellipsis; lint-all only

The user wants to look first and does not dare to press Export, because nothing says that a file name comes next and that Cancel is still possible. The three dots say it.  Off by default: the finding is nearly always true (35 of 36 read), but it changes only how a menu looks.

Default: OFF, hint.

**Wrong**

```pascal
unit ExportForms;

interface

uses
  Vcl.StdCtrls, Vcl.Forms, Vcl.Dialogs;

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
  end
end
```

**Right**

```pascal
unit ExportForms;

interface

uses
  Vcl.StdCtrls, Vcl.Forms, Vcl.Dialogs;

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
  end
end
```

## dfm-command-text-twice

Two items of one menu, or two buttons beside each other, have the same text and do different things; lint-all only

Two buttons say Delete. One deletes a line, the other the whole order, and the user finds out by trying.  Off by default: 22 findings in 25 sets of real source, 21 of them in one code base: too few to judge the rule.

Default: OFF, hint.

**Wrong**

```pascal
unit Orders.Form;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TOrderForm = class(TForm)
    OrderDeleteButton: TButton;
    LineDeleteButton: TButton;
    procedure OrderDeleteButtonClick(Sender: TObject);
    procedure LineDeleteButtonClick(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.OrderDeleteButtonClick(Sender: TObject);
begin
  Caption := 'No order';
end;

procedure TOrderForm.LineDeleteButtonClick(Sender: TObject);
begin
  Caption := 'No line';
end;

end.
```

```dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  Position = poScreenCenter
  object OrderDeleteButton: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Delete'
    TabOrder = 0
    OnClick = OrderDeleteButtonClick
  end
  object LineDeleteButton: TButton
    Left = 88
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Delete'
    TabOrder = 1
    OnClick = LineDeleteButtonClick
  end
end
```

**Right**

```pascal
unit Orders.Form;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TOrderForm = class(TForm)
    OrderDeleteButton: TButton;
    LineDeleteButton: TButton;
    procedure OrderDeleteButtonClick(Sender: TObject);
    procedure LineDeleteButtonClick(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.OrderDeleteButtonClick(Sender: TObject);
begin
  Caption := 'No order';
end;

procedure TOrderForm.LineDeleteButtonClick(Sender: TObject);
begin
  Caption := 'No line';
end;

end.
```

```dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  Position = poScreenCenter
  object OrderDeleteButton: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Delete order'
    TabOrder = 0
    OnClick = OrderDeleteButtonClick
  end
  object LineDeleteButton: TButton
    Left = 88
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Delete line'
    TabOrder = 1
    OnClick = LineDeleteButtonClick
  end
end
```

## dfm-control-cut-at-open

A control ends outside its parent at the size the window opens with, so the user sees all of it only after making the window larger; lint-all only

The form was made narrower after the button was placed. The window opens with 320 pixels inside, and the button ends at 333: its right border is cut off. The user sees it only after making the window wider.

Default: ON, hint. The code uses `Vcl.Forms, Vcl.StdCtrls`.

**Wrong**

```pascal
type
  TNarrowForm = class(TForm)
    StartImportButton: TButton;
    procedure StartImportButtonClick(Sender: TObject);
  end;

{$R *.dfm}

procedure TNarrowForm.StartImportButtonClick(Sender: TObject);
begin
  StartImportButton.Enabled := False;
end;
```

```dfm
object NarrowForm: TNarrowForm
  ClientHeight = 72
  ClientWidth = 320
  object StartImportButton: TButton
    Left = 220
    Top = 32
    Width = 113
    Height = 25
    Caption = 'Start import'
    OnClick = StartImportButtonClick
  end
end
```

**Right**

```pascal
type
  TNarrowForm = class(TForm)
    StartImportButton: TButton;
    procedure StartImportButtonClick(Sender: TObject);
  end;

{$R *.dfm}

procedure TNarrowForm.StartImportButtonClick(Sender: TObject);
begin
  StartImportButton.Enabled := False;
end;
```

```dfm
object NarrowForm: TNarrowForm
  ClientHeight = 72
  ClientWidth = 320
  object StartImportButton: TButton
    Left = 220
    Top = 32
    Width = 92
    Height = 25
    Caption = 'Start import'
    OnClick = StartImportButtonClick
  end
end
```

## dfm-control-never-on

A control is disabled or hidden in the form file, and no code names it: nobody can use it; lint-all only

The button is grey for ever. The user looks for the condition that turns it on, and there is none.

Default: ON, hint.

**Wrong**

```pascal
unit Orders.Form;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TOrderForm = class(TForm)
    PrintButton: TButton;
    procedure PrintButtonClick(Sender: TObject);
    procedure FormShow(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.FormShow(Sender: TObject);
begin
  Caption := 'Orders of today';
end;

procedure TOrderForm.PrintButtonClick(Sender: TObject);
begin
  Print;
end;

end.
```

```dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  Position = poScreenCenter
  OnShow = FormShow
  object PrintButton: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Print'
    Enabled = False
    OnClick = PrintButtonClick
  end
end
```

**Right**

```pascal
unit Orders.Form;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TOrderForm = class(TForm)
    PrintButton: TButton;
    procedure PrintButtonClick(Sender: TObject);
    procedure FormShow(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.FormShow(Sender: TObject);
begin
  Caption := 'Orders of today';
  PrintButton.Enabled := True;
end;

procedure TOrderForm.PrintButtonClick(Sender: TObject);
begin
  Print;
end;

end.
```

```dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  Position = poScreenCenter
  OnShow = FormShow
  object PrintButton: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Print'
    Enabled = False
    OnClick = PrintButtonClick
  end
end
```

## dfm-control-outside-parent

A control reaches past the edge of its parent, or lies wholly outside it, on a side where the parent does not grow with the window, so the user never sees that part, or a button does since the window frame of Windows 10 takes more room; lint-all only

The panel was made lower after the button was placed. Windows draws a control only inside its parent, and a panel with alTop does not become higher with the window, so the lower part of the button is never seen.

Default: ON, hint.

**Wrong**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 200
  ClientWidth = 320
  object TopPanel: TPanel
    Left = 0
    Top = 0
    Width = 320
    Height = 30
    Align = alTop
    object SaveButton: TButton
      Left = 8
      Top = 16
      Width = 75
      Height = 25
      Caption = 'Save'
      OnClick = SaveButtonClick
    end
  end
end
```

**Right**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 200
  ClientWidth = 320
  object TopPanel: TPanel
    Left = 0
    Top = 0
    Width = 320
    Height = 49
    Align = alTop
    object SaveButton: TButton
      Left = 8
      Top = 16
      Width = 75
      Height = 25
      Caption = 'Save'
      OnClick = SaveButtonClick
    end
  end
end
```

## dfm-control-overlap

Two controls of one parent overlap by a narrow strip at their edges; lint-all only

The edit field covers the lower edge of the button. It happens when a control is made higher and the ones below it stay where they were.

Default: OFF, info.

**Wrong**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 420
  Font.Height = -11
  Font.Name = 'Tahoma'
  object FindButton: TButton
    Left = 8
    Top = 8
    Width = 120
    Height = 25
    Caption = 'Find order'
    TabOrder = 0
    OnClick = FindButtonClick
  end
  object NumberEdit: TEdit
    Left = 8
    Top = 28
    Width = 120
    Height = 21
    TabOrder = 1
    OnChange = NumberEditChange
  end
end
```

**Right**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 420
  Font.Height = -11
  Font.Name = 'Tahoma'
  object FindButton: TButton
    Left = 8
    Top = 8
    Width = 120
    Height = 25
    Caption = 'Find order'
    TabOrder = 0
    OnClick = FindButtonClick
  end
  object NumberEdit: TEdit
    Left = 8
    Top = 40
    Width = 120
    Height = 21
    TabOrder = 1
    OnChange = NumberEditChange
  end
end
```

## dfm-controls-same-place

Two controls of one parent have the same place, or one lies inside the other, and no code shows or hides one of them; lint-all only

The second edit field lies over the first one, and no code shows them in turn. The user never sees the first one, but the Tab key still stops there.

Default: OFF, info.

**Wrong**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 420
  Font.Height = -11
  Font.Name = 'Tahoma'
  object StreetEdit: TEdit
    Left = 8
    Top = 8
    Width = 200
    Height = 21
    TabOrder = 0
    OnChange = StreetEditChange
  end
  object TownEdit: TEdit
    Left = 8
    Top = 8
    Width = 200
    Height = 21
    TabOrder = 1
    OnChange = TownEditChange
  end
end
```

**Right**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 420
  Font.Height = -11
  Font.Name = 'Tahoma'
  object StreetEdit: TEdit
    Left = 8
    Top = 8
    Width = 200
    Height = 21
    TabOrder = 0
    OnChange = StreetEditChange
  end
  object TownEdit: TEdit
    Left = 8
    Top = 40
    Width = 200
    Height = 21
    TabOrder = 1
    OnChange = TownEditChange
  end
end
```

## dfm-default-caption

The user reads a text of the designer: Button1, Label1, Edit1, Form1; lint-all only

The user reads "Label1" and takes the program for unfinished.

Default: ON, hint.

**Wrong**

```pascal
unit Orders.Form;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TOrderForm = class(TForm)
    Label1: TLabel;
  end;

implementation

{$R *.dfm}

end.
```

```dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  Position = poScreenCenter
  object Label1: TLabel
    Left = 8
    Top = 8
    Width = 60
    Height = 13
    Caption = 'Label1'
  end
end
```

**Right**

```pascal
unit Orders.Form;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TOrderForm = class(TForm)
    Label1: TLabel;
  end;

implementation

{$R *.dfm}

end.
```

```dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  Position = poScreenCenter
  object Label1: TLabel
    Left = 8
    Top = 8
    Width = 60
    Height = 13
    Caption = 'Order number'
  end
end
```

## dfm-default-twice

Two buttons of a form have Default = True: Enter presses only one of them; lint-all only

Enter presses only one of the two buttons, whichever the form asks first. Which one that is changes when somebody changes the order of the controls.  Off by default: 8 findings in 24 sets of real source are too few to judge the rule (8 read, 8 right and worth a change).

Default: OFF, hint.

**Wrong**

```dfm
object SearchForm: TSearchForm
  ClientHeight = 120
  ClientWidth = 320
  object SearchButton: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Search'
    Default = True
    OnClick = SearchButtonClick
  end
  object PrintButton: TButton
    Left = 89
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Print'
    Default = True
    OnClick = PrintButtonClick
  end
end
```

**Right**

```dfm
object SearchForm: TSearchForm
  ClientHeight = 120
  ClientWidth = 320
  object SearchButton: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Search'
    Default = True
    OnClick = SearchButtonClick
  end
  object PrintButton: TButton
    Left = 89
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Print'
    OnClick = PrintButtonClick
  end
end
```

## dfm-destructive-default

A button that deletes, discards or overwrites has Default = True, so Enter does it; lint-all only

People press Enter before they read. Here that deletes the customer.  Off by default: no form in 24 sets of real source has this mistake, so its precision is not measured.

Default: OFF, hint.

**Wrong**

```dfm
object CustomerForm: TCustomerForm
  ClientHeight = 120
  ClientWidth = 320
  object DeleteButton: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Delete'
    Default = True
    OnClick = DeleteButtonClick
  end
  object KeepButton: TButton
    Left = 89
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Keep'
    OnClick = KeepButtonClick
  end
end
```

**Right**

```dfm
object CustomerForm: TCustomerForm
  ClientHeight = 120
  ClientWidth = 320
  object DeleteButton: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Delete'
    OnClick = DeleteButtonClick
  end
  object KeepButton: TButton
    Left = 89
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Keep'
    Default = True
    OnClick = KeepButtonClick
  end
end
```

## dfm-dialog-no-default

Enter does nothing in a dialog with an OK button: no button has Default = True; lint-all only

The user types a name and presses Enter. The dialog stays open, and he has to take the mouse or the Tab key to reach OK.  On by default. In 25 sets of real source 31 findings; 29 were read, 26 of them were right and worth a change.

Default: ON, hint.

**Wrong**

```pascal
unit RenameDialogs;

interface

uses
  Vcl.Forms, Vcl.StdCtrls;

type
  TRenameDialog = class(TForm)
    NameEdit: TEdit;
    OkButton: TButton;
    CancelButton: TButton;
    procedure NameEditChange(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TRenameDialog.NameEditChange(Sender: TObject);
begin
  OkButton.Enabled:= NameEdit.Text <> '';
end;

end.
```

```dfm
object RenameDialog: TRenameDialog
  BorderStyle = bsDialog
  ClientHeight = 120
  ClientWidth = 320
  object NameEdit: TEdit
    Left = 8
    Top = 8
    Width = 300
    Height = 21
    TextHint = 'New name'
    OnChange = NameEditChange
  end
  object OkButton: TButton
    Left = 152
    Top = 80
    Width = 75
    Height = 25
    Caption = 'OK'
    ModalResult = 1
  end
  object CancelButton: TButton
    Left = 233
    Top = 80
    Width = 75
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
  end
end
```

**Right**

```pascal
unit RenameDialogs;

interface

uses
  Vcl.Forms, Vcl.StdCtrls;

type
  TRenameDialog = class(TForm)
    NameEdit: TEdit;
    OkButton: TButton;
    CancelButton: TButton;
    procedure NameEditChange(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TRenameDialog.NameEditChange(Sender: TObject);
begin
  OkButton.Enabled:= NameEdit.Text <> '';
end;

end.
```

```dfm
object RenameDialog: TRenameDialog
  BorderStyle = bsDialog
  ClientHeight = 120
  ClientWidth = 320
  object NameEdit: TEdit
    Left = 8
    Top = 8
    Width = 300
    Height = 21
    TextHint = 'New name'
    OnChange = NameEditChange
  end
  object OkButton: TButton
    Left = 152
    Top = 80
    Width = 75
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
  end
  object CancelButton: TButton
    Left = 233
    Top = 80
    Width = 75
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
  end
end
```

## dfm-dialog-no-escape

Esc does nothing in a dialog: no button has Cancel = True and no code looks at the key; lint-all only

Everybody presses Esc to leave a dialog without a change. Here nothing happens: `ModalResult = 2` says what a click means, only `Cancel = True` makes the button hear the key.  On by default. In 25 sets of real source 123 findings; 30 were read, 27 of them were right and worth a change.

Default: ON, hint.

**Wrong**

```pascal
unit RenameDialogs;

interface

uses
  Vcl.Forms, Vcl.StdCtrls;

type
  TRenameDialog = class(TForm)
    OkButton: TButton;
    CancelButton: TButton;
  end;

implementation

{$R *.dfm}

end.
```

```dfm
object RenameDialog: TRenameDialog
  BorderStyle = bsDialog
  ClientHeight = 120
  ClientWidth = 320
  object OkButton: TButton
    Left = 152
    Top = 80
    Width = 75
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
  end
  object CancelButton: TButton
    Left = 233
    Top = 80
    Width = 75
    Height = 25
    Caption = 'Cancel'
    ModalResult = 2
  end
end
```

**Right**

```pascal
unit RenameDialogs;

interface

uses
  Vcl.Forms, Vcl.StdCtrls;

type
  TRenameDialog = class(TForm)
    OkButton: TButton;
    CancelButton: TButton;
  end;

implementation

{$R *.dfm}

end.
```

```dfm
object RenameDialog: TRenameDialog
  BorderStyle = bsDialog
  ClientHeight = 120
  ClientWidth = 320
  object OkButton: TButton
    Left = 152
    Top = 80
    Width = 75
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
  end
  object CancelButton: TButton
    Left = 233
    Top = 80
    Width = 75
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
  end
end
```

## dfm-dialog-position

A dialog opens at a fixed point of the screen instead of over its owner; lint-all only

The program runs on the right screen, and its question appears on the left one, where the form stood in the designer. The user sees a program that does not answer.  On by default. In 23 sets of real source 92 findings; 40 were read, all of them opened where the form was drawn or where Windows put it.

Default: ON, hint.

**Wrong**

```pascal
unit NameForms;

interface

uses
  Vcl.Controls, Vcl.StdCtrls, Vcl.Forms;

type
  TNameForm = class(TForm)
    NameEdit: TEdit;
    OkButton: TButton;
    CancelButton: TButton;
    procedure NameEditChange(Sender: TObject);
  public
    class function Ask: Boolean; static;
  end;

implementation

{$R *.dfm}

procedure TNameForm.NameEditChange(Sender: TObject);
begin
  OkButton.Enabled := NameEdit.Text <> '';
end;

class function TNameForm.Ask: Boolean;
begin
  var Dialog := TNameForm.Create(nil);
  try
    Result := Dialog.ShowModal = mrOk;
  finally
    Dialog.Free;
  end;
end;

end.
```

```dfm
object NameForm: TNameForm
  Left = 240
  Top = 160
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object NameEdit: TEdit
    Left = 8
    Top = 8
    Width = 200
    Height = 21
    OnChange = NameEditChange
  end
  object OkButton: TButton
    Left = 8
    Top = 48
    Width = 75
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
  end
  object CancelButton: TButton
    Left = 91
    Top = 48
    Width = 75
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
  end
end
```

**Right**

```pascal
unit NameForms;

interface

uses
  Vcl.Controls, Vcl.StdCtrls, Vcl.Forms;

type
  TNameForm = class(TForm)
    NameEdit: TEdit;
    OkButton: TButton;
    CancelButton: TButton;
    procedure NameEditChange(Sender: TObject);
  public
    class function Ask: Boolean; static;
  end;

implementation

{$R *.dfm}

procedure TNameForm.NameEditChange(Sender: TObject);
begin
  OkButton.Enabled := NameEdit.Text <> '';
end;

class function TNameForm.Ask: Boolean;
begin
  var Dialog := TNameForm.Create(nil);
  try
    Result := Dialog.ShowModal = mrOk;
  finally
    Dialog.Free;
  end;
end;

end.
```

```dfm
object NameForm: TNameForm
  Left = 240
  Top = 160
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  Position = poOwnerFormCenter
  object NameEdit: TEdit
    Left = 8
    Top = 8
    Width = 200
    Height = 21
    OnChange = NameEditChange
  end
  object OkButton: TButton
    Left = 8
    Top = 48
    Width = 75
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
  end
  object CancelButton: TButton
    Left = 91
    Top = 48
    Width = 75
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
  end
end
```

## dfm-duplicate-tab-order

Two sibling controls of a form file store the same TabOrder -- the Tab key visits them in an arbitrary order

With the same number twice the Tab key jumps as it likes, and after the next save in the designer in another way. People who type without looking put the town into the street.

Default: ON, info.

**Wrong**

```dfm
object AddressForm: TAddressForm
  object StreetEdit: TDBEdit
    DataField = 'STREET'
    DataSource = AddressSource
    TabOrder = 0
  end
  object TownEdit: TDBEdit
    DataField = 'TOWN'
    DataSource = AddressSource
    TabOrder = 1
  end
  object ZipEdit: TDBEdit
    DataField = 'ZIP'
    DataSource = AddressSource
    TabOrder = 1
  end
end
```

**Right**

```dfm
object AddressForm: TAddressForm
  object StreetEdit: TDBEdit
    DataField = 'STREET'
    DataSource = AddressSource
    TabOrder = 0
  end
  object ZipEdit: TDBEdit
    DataField = 'ZIP'
    DataSource = AddressSource
    TabOrder = 1
  end
  object TownEdit: TDBEdit
    DataField = 'TOWN'
    DataSource = AddressSource
    TabOrder = 2
  end
end
```

## dfm-ellipsis-dots

A caption ends in two or four dots instead of an ellipsis; lint-all only

Two dots look like a full stop too many. Next to Open... and Print... the user sees that somebody did not look at the menu again.  Off by default: 5 findings in 23 sets of real source, all true, are too few to judge the rule.

Default: OFF, hint.

**Wrong**

```dfm
object EditorForm: TEditorForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object FontButton: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Font..'
    OnClick = FontButtonClick
  end
end
```

**Right**

```dfm
object EditorForm: TEditorForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object FontButton: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Font...'
    OnClick = FontButtonClick
  end
end
```

## dfm-font-too-small

The text of a control is smaller than 8 points; lint-all only

Six points can be read on the screen of the programmer, but not by everybody who has to read the terms.  Off by default: 16 findings in 24 sets of real source are too few to judge the rule (16 read, 14 right and worth a change).

Default: OFF, hint.

**Wrong**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  object TermsLabel: TLabel
    Left = 8
    Top = 8
    Width = 200
    Height = 11
    Caption = 'Prices without tax'
    Font.Height = -8
    Font.Name = 'Tahoma'
    ParentFont = False
  end
end
```

**Right**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  object TermsLabel: TLabel
    Left = 8
    Top = 8
    Width = 200
    Height = 13
    Caption = 'Prices without tax'
    Font.Height = -11
    Font.Name = 'Tahoma'
    ParentFont = False
  end
end
```

## dfm-form-not-scaled

One form has Scaled = False, the others of the program do not: with large fonts it stays small beside them; lint-all only

With large fonts in Windows all windows grow except this one: its texts no longer fit into its labels.  Off by default: 136 findings in 25 sets of real source; 24 were read, all true, but only 14 worth a change.

Default: OFF, hint.

**Wrong**

```pascal
unit Customers.Form;

interface

uses
  Vcl.Forms;

type
  TCustomersForm = class(TForm)
    procedure Reload;
  end;

implementation

{$R *.dfm}

procedure TCustomersForm.Reload;
begin
  Caption := 'Customers of today';
end;

end.
```

```dfm
object CustomersForm: TCustomersForm
  Caption = 'Customers'
  ClientHeight = 120
  ClientWidth = 320
  Position = poScreenCenter
end
```

```pascal
unit Items.Form;

interface

uses
  Vcl.Forms;

type
  TItemsForm = class(TForm)
    procedure Reload;
  end;

implementation

{$R *.dfm}

procedure TItemsForm.Reload;
begin
  Caption := 'Items of today';
end;

end.
```

```dfm
object ItemsForm: TItemsForm
  Caption = 'Items'
  ClientHeight = 120
  ClientWidth = 320
  Position = poScreenCenter
end
```

```pascal
unit Prices.Form;

interface

uses
  Vcl.Forms;

type
  TPricesForm = class(TForm)
    procedure Reload;
  end;

implementation

{$R *.dfm}

procedure TPricesForm.Reload;
begin
  Caption := 'Prices of today';
end;

end.
```

```dfm
object PricesForm: TPricesForm
  Caption = 'Prices'
  ClientHeight = 120
  ClientWidth = 320
  Position = poScreenCenter
end
```

```pascal
unit Invoices.Form;

interface

uses
  Vcl.Forms;

type
  TInvoicesForm = class(TForm)
    procedure Reload;
  end;

implementation

{$R *.dfm}

procedure TInvoicesForm.Reload;
begin
  Caption := 'Invoices of today';
end;

end.
```

```dfm
object InvoicesForm: TInvoicesForm
  Caption = 'Invoices'
  ClientHeight = 120
  ClientWidth = 320
  Position = poScreenCenter
end
```

```pascal
unit Notes.Form;

interface

uses
  Vcl.Forms;

type
  TNotesForm = class(TForm)
    procedure Reload;
  end;

implementation

{$R *.dfm}

procedure TNotesForm.Reload;
begin
  Caption := 'Notes of today';
end;

end.
```

```dfm
object NotesForm: TNotesForm
  Caption = 'Notes'
  ClientHeight = 120
  ClientWidth = 320
  Position = poScreenCenter
  Scaled = False
end
```

**Right**

```pascal
unit Customers.Form;

interface

uses
  Vcl.Forms;

type
  TCustomersForm = class(TForm)
    procedure Reload;
  end;

implementation

{$R *.dfm}

procedure TCustomersForm.Reload;
begin
  Caption := 'Customers of today';
end;

end.
```

```dfm
object CustomersForm: TCustomersForm
  Caption = 'Customers'
  ClientHeight = 120
  ClientWidth = 320
  Position = poScreenCenter
end
```

```pascal
unit Items.Form;

interface

uses
  Vcl.Forms;

type
  TItemsForm = class(TForm)
    procedure Reload;
  end;

implementation

{$R *.dfm}

procedure TItemsForm.Reload;
begin
  Caption := 'Items of today';
end;

end.
```

```dfm
object ItemsForm: TItemsForm
  Caption = 'Items'
  ClientHeight = 120
  ClientWidth = 320
  Position = poScreenCenter
end
```

```pascal
unit Prices.Form;

interface

uses
  Vcl.Forms;

type
  TPricesForm = class(TForm)
    procedure Reload;
  end;

implementation

{$R *.dfm}

procedure TPricesForm.Reload;
begin
  Caption := 'Prices of today';
end;

end.
```

```dfm
object PricesForm: TPricesForm
  Caption = 'Prices'
  ClientHeight = 120
  ClientWidth = 320
  Position = poScreenCenter
end
```

```pascal
unit Invoices.Form;

interface

uses
  Vcl.Forms;

type
  TInvoicesForm = class(TForm)
    procedure Reload;
  end;

implementation

{$R *.dfm}

procedure TInvoicesForm.Reload;
begin
  Caption := 'Invoices of today';
end;

end.
```

```dfm
object InvoicesForm: TInvoicesForm
  Caption = 'Invoices'
  ClientHeight = 120
  ClientWidth = 320
  Position = poScreenCenter
end
```

```pascal
unit Notes.Form;

interface

uses
  Vcl.Forms;

type
  TNotesForm = class(TForm)
    procedure Reload;
  end;

implementation

{$R *.dfm}

procedure TNotesForm.Reload;
begin
  Caption := 'Notes of today';
end;

end.
```

```dfm
object NotesForm: TNotesForm
  Caption = 'Notes'
  ClientHeight = 120
  ClientWidth = 320
  Position = poScreenCenter
end
```

## dfm-form-off-screen

A form with Position = poDesigned was saved at a place outside the screen; lint-all only

The programmer had two monitors and saved the form on the second one. On a computer with one monitor the window opens where nobody can see it, and a dialog then blocks the program.  Off by default: 1 finding in 25 sets of real source is too few to judge the rule (read, right).

Default: OFF, warning.

**Wrong**

```pascal
unit Orders.Form;

interface

uses
  Vcl.Forms;

type
  TOrderForm = class(TForm)
    procedure Reload;
  end;

implementation

{$R *.dfm}

procedure TOrderForm.Reload;
begin
  Caption := 'Orders of today';
end;

end.
```

```dfm
object OrderForm: TOrderForm
  Left = 2210
  Top = 140
  BorderStyle = bsDialog
  Caption = 'Orders'
  ClientHeight = 300
  ClientWidth = 400
end
```

**Right**

```pascal
unit Orders.Form;

interface

uses
  Vcl.Forms;

type
  TOrderForm = class(TForm)
    procedure Reload;
  end;

implementation

{$R *.dfm}

procedure TOrderForm.Reload;
begin
  Caption := 'Orders of today';
end;

end.
```

```dfm
object OrderForm: TOrderForm
  Left = 2210
  Top = 140
  BorderStyle = bsDialog
  Caption = 'Orders'
  Position = poScreenCenter
  ClientHeight = 300
  ClientWidth = 400
end
```

## dfm-hint-too-long

A hint has more than 25 words; lint-all only

The VCL hides a hint after 2.5 seconds. The user is in the middle of the second line when the text goes away, and has to move the mouse out and in again.  Off by default: 6 findings in 23 sets of real source, all true, are too few to judge the rule.

Default: OFF, hint.

**Wrong**

```dfm
object ExportForm: TExportForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object KeepBox: TCheckBox
    Left = 8
    Top = 8
    Width = 200
    Height = 17
    Hint = 
      'If you switch this on, the program does not write over a file tha' +
      't exists, but gives the old one another name with the date and th' +
      'e time at its end before it saves'
    Caption = 'Keep the old file'
    OnClick = KeepBoxClick
    ShowHint = True
  end
end
```

**Right**

```dfm
object ExportForm: TExportForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object KeepBox: TCheckBox
    Left = 8
    Top = 8
    Width = 200
    Height = 17
    Hint = 'Renames an existing file before it saves the new one'
    Caption = 'Keep the old file'
    OnClick = KeepBoxClick
    ShowHint = True
  end
end
```

## dfm-icon-button-no-hint

A button shows a picture without a caption and has no hint; lint-all only

The button shows a picture and says nothing. A new user has to press it to learn what it does, and a screen reader has nothing to read out.  On by default. In 25 sets of real source 202 findings; 26 were read, 25 of them were right and worth a change.

Default: ON, hint.

**Wrong**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  object PrintButton: TSpeedButton
    Left = 8
    Top = 8
    Width = 23
    Height = 22
    Glyph.Data = {
      0A0B0C0D}
    OnClick = PrintButtonClick
  end
end
```

**Right**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  object PrintButton: TSpeedButton
    Left = 8
    Top = 8
    Width = 23
    Height = 22
    Hint = 'Print the order'
    Glyph.Data = {
      0A0B0C0D}
    OnClick = PrintButtonClick
  end
end
```

## dfm-input-no-label

An edit, combo box or similar input has no label beside or above it and no TextHint; lint-all only

The second field stands alone. Only the programmer knows that it is for the city.  Off by default: of 20 findings read in real source 5 were right and worth a change. The others are fields that the row, the column or the control beside them explains, and forms of demos.

Default: OFF, hint.

**Wrong**

```pascal
unit OrderForms;

interface

uses
  Vcl.Forms, Vcl.StdCtrls;

type
  TOrderForm = class(TForm)
    NameLabel: TLabel;
    NameEdit: TEdit;
    CityEdit: TEdit;
    procedure NameEditChange(Sender: TObject);
    procedure CityEditChange(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.NameEditChange(Sender: TObject);
begin
  Caption:= NameEdit.Text;
end;

procedure TOrderForm.CityEditChange(Sender: TObject);
begin
  Hint:= CityEdit.Text;
end;

end.
```

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  object NameLabel: TLabel
    Left = 8
    Top = 11
    Width = 40
    Height = 13
    Caption = 'Name'
  end
  object NameEdit: TEdit
    Left = 60
    Top = 8
    Width = 150
    Height = 21
    OnChange = NameEditChange
  end
  object CityEdit: TEdit
    Left = 60
    Top = 60
    Width = 150
    Height = 21
    OnChange = CityEditChange
  end
end
```

**Right**

```pascal
unit OrderForms;

interface

uses
  Vcl.Forms, Vcl.StdCtrls;

type
  TOrderForm = class(TForm)
    NameLabel: TLabel;
    NameEdit: TEdit;
    CityLabel: TLabel;
    CityEdit: TEdit;
    procedure NameEditChange(Sender: TObject);
    procedure CityEditChange(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.NameEditChange(Sender: TObject);
begin
  Caption:= NameEdit.Text;
end;

procedure TOrderForm.CityEditChange(Sender: TObject);
begin
  Hint:= CityEdit.Text;
end;

end.
```

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  object NameLabel: TLabel
    Left = 8
    Top = 11
    Width = 40
    Height = 13
    Caption = 'Name'
  end
  object NameEdit: TEdit
    Left = 60
    Top = 8
    Width = 150
    Height = 21
    OnChange = NameEditChange
  end
  object CityLabel: TLabel
    Left = 8
    Top = 63
    Width = 40
    Height = 13
    Caption = 'City'
  end
  object CityEdit: TEdit
    Left = 60
    Top = 60
    Width = 150
    Height = 21
    OnChange = CityEditChange
  end
end
```

## dfm-label-overlap

The text of a label lies under another control or on another text, so the user cannot read all of it; lint-all only

The label has grown with its text and runs under the edit field. The user reads "Name of" and guesses the rest.

Default: ON, hint.

**Wrong**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 420
  Font.Height = -11
  Font.Name = 'Tahoma'
  object NameLabel: TLabel
    Left = 8
    Top = 11
    Width = 105
    Height = 13
    Caption = 'Name of the customer'
  end
  object NameEdit: TEdit
    Left = 60
    Top = 8
    Width = 200
    Height = 21
    TabOrder = 0
    OnChange = NameEditChange
  end
end
```

**Right**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 420
  Font.Height = -11
  Font.Name = 'Tahoma'
  object NameLabel: TLabel
    Left = 8
    Top = 11
    Width = 105
    Height = 13
    Caption = 'Name of the customer'
  end
  object NameEdit: TEdit
    Left = 124
    Top = 8
    Width = 200
    Height = 21
    TabOrder = 0
    OnChange = NameEditChange
  end
end
```

## dfm-mixed-fonts

The texts of a form use several font faces, or more than three sizes: one finding per form; lint-all only

One label came from another form and kept its font. It looks like a mistake, and it is one more font that the PC of the customer must have.

Default: OFF, hint.

**Wrong**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object NameLabel: TLabel
    Left = 8
    Top = 8
    Width = 60
    Height = 13
    Caption = 'Name'
  end
  object CityLabel: TLabel
    Left = 8
    Top = 32
    Width = 60
    Height = 13
    Caption = 'City'
    Font.Height = -11
    Font.Name = 'Times New Roman'
    ParentFont = False
  end
end
```

**Right**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object NameLabel: TLabel
    Left = 8
    Top = 8
    Width = 60
    Height = 13
    Caption = 'Name'
  end
  object CityLabel: TLabel
    Left = 8
    Top = 32
    Width = 60
    Height = 13
    Caption = 'City'
    Font.Height = -11
    Font.Name = 'Tahoma'
    ParentFont = False
  end
end
```

## dfm-old-bevel

A control has the raised or lowered 3D border of old Windows: a bevel, or a panel with BevelOuter, also when the form does not say so because it is the default of the class; lint-all only

Nobody chose this border. A new panel is raised by default, the form does not say so, and the form looks like Windows 95 beside the flat controls of today.  Off by default: a border is a matter of taste. In six sets of real source 35 findings were read; all of them have the border, and for 33 a flat look would be better. The two others mark a sample of a colour or font on purpose.

Default: OFF, hint.

**Wrong**

```pascal
unit Orders.Form;

interface

uses
  Vcl.ExtCtrls, Vcl.Forms;

type
  TOrdersForm = class(TForm)
    ButtonPanel: TPanel;
  end;

implementation

{$R *.dfm}

end.
```

```dfm
object OrdersForm: TOrdersForm
  Caption = 'Orders'
  object ButtonPanel: TPanel
    Align = alBottom
    Height = 41
  end
end
```

**Right**

```pascal
unit Orders.Form;

interface

uses
  Vcl.ExtCtrls, Vcl.Forms;

type
  TOrdersForm = class(TForm)
    ButtonPanel: TPanel;
  end;

implementation

{$R *.dfm}

end.
```

```dfm
object OrdersForm: TOrdersForm
  Caption = 'Orders'
  object ButtonPanel: TPanel
    Align = alBottom
    BevelOuter = bvNone
    Height = 41
  end
end
```

## dfm-radio-count

A single radio button, or more than seven in one group; lint-all only

Nine round buttons fill the window, and the eye has to go through all of them. A list takes one line and grows without a new layout.  Off by default: 28 findings in 23 sets of real source were read. All are true, but most stand in demo programs and few are worth a change.

Default: OFF, hint.

**Wrong**

```dfm
object ColourForm: TColourForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object ColourGroup: TRadioGroup
    Left = 8
    Top = 8
    Width = 120
    Height = 100
    Caption = 'Colour'
    ItemIndex = 0
    Items.Strings = (
      'Black'
      'White'
      'Red'
      'Green'
      'Blue'
      'Yellow'
      'Grey'
      'Brown'
      'Orange')
    OnClick = ColourChange
  end
end
```

**Right**

```dfm
object ColourForm: TColourForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object ColourBox: TComboBox
    Left = 8
    Top = 8
    Width = 120
    Height = 21
    Style = csDropDownList
    ItemIndex = 0
    Items.Strings = (
      'Black'
      'White'
      'Red'
      'Green'
      'Blue'
      'Yellow'
      'Grey'
      'Brown'
      'Orange')
    OnClick = ColourChange
  end
end
```

## dfm-radio-none-selected

A radio group opens without a selected option, and no code selects one; lint-all only

The group opens with nothing chosen. The user goes on without noticing it, and the program works with `ItemIndex = -1`.  Off by default: 15 findings in 24 sets of real source are too few to judge the rule (4 read, 3 right and worth a change).

Default: OFF, hint.

**Wrong**

```dfm
object PrintForm: TPrintForm
  ClientHeight = 120
  ClientWidth = 320
  object PaperGroup: TRadioGroup
    Left = 8
    Top = 8
    Width = 150
    Height = 80
    Caption = 'Paper'
    Items.Strings = (
      'Portrait'
      'Landscape')
    OnClick = PaperGroupClick
  end
end
```

**Right**

```dfm
object PrintForm: TPrintForm
  ClientHeight = 120
  ClientWidth = 320
  object PaperGroup: TRadioGroup
    Left = 8
    Top = 8
    Width = 150
    Height = 80
    Caption = 'Paper'
    ItemIndex = 0
    Items.Strings = (
      'Portrait'
      'Landscape')
    OnClick = PaperGroupClick
  end
end
```

## dfm-resize-leaves-empty

The window can be made larger, but its grid, list or memo keeps its size; lint-all only

The user makes the window larger to see more orders, and gets a grey area beside the same few lines.

Default: ON, hint.

**Wrong**

```pascal
unit Orders.Form;

interface

uses
  System.Classes, Vcl.Forms, Vcl.Grids;

type
  TOrderForm = class(TForm)
    OrderGrid: TStringGrid;
  public
    procedure ShowOrders(ACount: Integer);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.ShowOrders(ACount: Integer);
begin
  OrderGrid.RowCount := ACount + 1;
end;

end.
```

```dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  ClientHeight = 300
  ClientWidth = 400
  Position = poScreenCenter
  object OrderGrid: TStringGrid
    Left = 0
    Top = 0
    Width = 400
    Height = 300
  end
end
```

**Right**

```pascal
unit Orders.Form;

interface

uses
  System.Classes, Vcl.Forms, Vcl.Grids;

type
  TOrderForm = class(TForm)
    OrderGrid: TStringGrid;
  public
    procedure ShowOrders(ACount: Integer);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.ShowOrders(ACount: Integer);
begin
  OrderGrid.RowCount := ACount + 1;
end;

end.
```

```dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  ClientHeight = 300
  ClientWidth = 400
  Position = poScreenCenter
  object OrderGrid: TStringGrid
    Left = 0
    Top = 0
    Width = 400
    Height = 300
    Align = alClient
  end
end
```

## dfm-scaled-at-load

TextHeight does not fit the font of the form, so the Delphi of the project (Delphi 5 and older) multiplies every control when it loads the form: controls leave the window (error), or stand closer to its edge or get too small for their text (warning); lint-all only

The font of the form was changed in a text editor, and `TextHeight` was not. In the designer the form looks right. The running program of Delphi 5 multiplies every control by 15/13, the window keeps its size, and the button at the right leaves it.  Off by default: it is only about programs of Delphi 5 and older. Checked with this lint configuration: `{"target_compiler": "5"}`.

Default: OFF, warning.

**Wrong**

```dfm
object OrderForm: TOrderForm
  Left = 200
  Top = 120
  Width = 408
  Height = 249
  Font.Charset = DEFAULT_CHARSET
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  PixelsPerInch = 96
  TextHeight = 13
  object SaveButton: TButton
    Left = 300
    Top = 170
    Width = 88
    Height = 25
    Caption = 'Save'
    TabOrder = 0
  end
end
```

**Right**

```dfm
object OrderForm: TOrderForm
  Left = 200
  Top = 120
  Width = 408
  Height = 249
  Font.Charset = DEFAULT_CHARSET
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  Scaled = False
  PixelsPerInch = 96
  TextHeight = 13
  object SaveButton: TButton
    Left = 300
    Top = 170
    Width = 88
    Height = 25
    Caption = 'Save'
    TabOrder = 0
  end
end
```

## dfm-shortcut-alt-letter

A shortcut Alt and a letter takes the key away from a menu or control with that underlined letter; lint-all only

Alt+F opens the File menu in every program. Here it starts the filter, because a shortcut comes before the underlined letter, and who works with the keyboard cannot open the menu.  Off by default: 4 findings in 23 sets of real source, all true, are too few to judge the rule.

Default: OFF, hint.

**Wrong**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  Menu = MainMenu
  object Actions: TActionList
    object FilterAction: TAction
      Caption = 'Filter'
      ShortCut = 32838
      OnExecute = FilterActionExecute
    end
  end
  object MainMenu: TMainMenu
    object FileMenu: TMenuItem
      Caption = '&File'
      object FilterItem: TMenuItem
        Action = FilterAction
      end
    end
  end
end
```

**Right**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  Menu = MainMenu
  object Actions: TActionList
    object FilterAction: TAction
      Caption = 'Filter'
      ShortCut = 24646
      OnExecute = FilterActionExecute
    end
  end
  object MainMenu: TMainMenu
    object FileMenu: TMenuItem
      Caption = '&File'
      object FilterItem: TMenuItem
        Action = FilterAction
      end
    end
  end
end
```

## dfm-shortcut-ctrl-alt

A shortcut Ctrl+Alt and a letter or digit: on many keyboards that is AltGr and types a character; lint-all only

Ctrl+Alt is the same as AltGr. On a German keyboard AltGr+E types the euro sign; in this program it opens a window instead.  Off by default: 13 findings in 24 sets of real source are too few to judge the rule (13 read, 13 right and worth a change).

Default: OFF, hint.

**Wrong**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Menu = MainMenu
  object MainMenu: TMainMenu
    object ExportItem: TMenuItem
      Caption = 'Export...'
      ShortCut = 49221
      OnClick = ExportItemClick
    end
  end
end
```

**Right**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Menu = MainMenu
  object MainMenu: TMainMenu
    object ExportItem: TMenuItem
      Caption = 'Export...'
      ShortCut = 24645
      OnClick = ExportItemClick
    end
  end
end
```

## dfm-shortcut-known-key

A shortcut everybody knows, Ctrl+C or Ctrl+S, does something else; lint-all only

The hand presses Ctrl+P to print, and the transfer stops. Keys that mean the same in every program are pressed without thinking.  Off by default: 40 findings in 23 sets of real source were read. All are true, but only about 24 are worth a change; the users of a program may know its keys.

Default: OFF, hint.

**Wrong**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  Menu = MainMenu
  object Actions: TActionList
    object PauseAction: TAction
      Caption = 'Pause'
      ShortCut = 16464
      OnExecute = PauseActionExecute
    end
  end
  object MainMenu: TMainMenu
    object PauseItem: TMenuItem
      Action = PauseAction
    end
  end
end
```

**Right**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  Menu = MainMenu
  object Actions: TActionList
    object PauseAction: TAction
      Caption = 'Pause'
      ShortCut = 24656
      OnExecute = PauseActionExecute
    end
  end
  object MainMenu: TMainMenu
    object PauseItem: TMenuItem
      Action = PauseAction
    end
  end
end
```

## dfm-skin-differs

A DevExpress control has its own SkinName, NativeStyle or Kind, different from the skin controller of the program; one finding per form; lint-all only

The user chooses another skin, and this one button keeps the old one.

Default: OFF, hint.

**Wrong**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object SkinController: TdxSkinController
    NativeStyle = False
    SkinName = 'WXI'
  end
  object SaveButton: TcxButton
    Left = 8
    Top = 8
    Width = 121
    Height = 21
    Caption = 'Save'
    LookAndFeel.SkinName = 'Office2019Black'
    OnClick = SaveButtonClick
  end
end
```

**Right**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object SkinController: TdxSkinController
    NativeStyle = False
    SkinName = 'WXI'
  end
  object SaveButton: TcxButton
    Left = 8
    Top = 8
    Width = 121
    Height = 21
    Caption = 'Save'
    OnClick = SaveButtonClick
  end
end
```

## dfm-submenu-ellipsis

A menu item that opens a submenu ends in dots, which promise a dialog; lint-all only

Dots behind a menu text promise a window that asks for more. This item opens a submenu, and the arrow says that already.  Off by default: 2 findings in 24 sets of real source are too few to judge the rule (2 read, 2 right and worth a change).

Default: OFF, hint.

**Wrong**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Menu = MainMenu
  object MainMenu: TMainMenu
    object ExportItem: TMenuItem
      Caption = 'Export...'
      object PdfItem: TMenuItem
        Caption = 'PDF'
        OnClick = PdfItemClick
      end
    end
  end
end
```

**Right**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Menu = MainMenu
  object MainMenu: TMainMenu
    object ExportItem: TMenuItem
      Caption = 'Export'
      object PdfItem: TMenuItem
        Caption = 'PDF'
        OnClick = PdfItemClick
      end
    end
  end
end
```

## dfm-tab-order-not-visual

The Tab key goes from one control to the control above it in the same column, or to the left of it in the same row

The street was added last and got the last TabOrder. The Tab key goes from the name to the city, and then back up to the street.

Default: ON, hint.

**Wrong**

```pascal
unit AddressForms;

interface

uses
  Vcl.Forms, Vcl.StdCtrls;

type
  TAddressForm = class(TForm)
    NameEdit: TEdit;
    StreetEdit: TEdit;
    CityEdit: TEdit;
  public
    function Address: string;
  end;

implementation

{$R *.dfm}

function TAddressForm.Address: string;
begin
  Result := NameEdit.Text + ', ' + StreetEdit.Text + ', ' + CityEdit.Text;
end;

end.
```

```dfm
object AddressForm: TAddressForm
  Caption = 'Address'
  ClientHeight = 160
  ClientWidth = 300
  object NameEdit: TEdit
    Left = 16
    Top = 16
    Width = 200
    Height = 23
    TabOrder = 0
  end
  object StreetEdit: TEdit
    Left = 16
    Top = 56
    Width = 200
    Height = 23
    TabOrder = 2
  end
  object CityEdit: TEdit
    Left = 16
    Top = 96
    Width = 200
    Height = 23
    TabOrder = 1
  end
end
```

**Right**

```pascal
unit AddressForms;

interface

uses
  Vcl.Forms, Vcl.StdCtrls;

type
  TAddressForm = class(TForm)
    NameEdit: TEdit;
    StreetEdit: TEdit;
    CityEdit: TEdit;
  public
    function Address: string;
  end;

implementation

{$R *.dfm}

function TAddressForm.Address: string;
begin
  Result := NameEdit.Text + ', ' + StreetEdit.Text + ', ' + CityEdit.Text;
end;

end.
```

```dfm
object AddressForm: TAddressForm
  Caption = 'Address'
  ClientHeight = 160
  ClientWidth = 300
  object NameEdit: TEdit
    Left = 16
    Top = 16
    Width = 200
    Height = 23
    TabOrder = 0
  end
  object StreetEdit: TEdit
    Left = 16
    Top = 56
    Width = 200
    Height = 23
    TabOrder = 1
  end
  object CityEdit: TEdit
    Left = 16
    Top = 96
    Width = 200
    Height = 23
    TabOrder = 2
  end
end
```

## dfm-tabs-single

A page control has a single tab, and no code adds another; lint-all only

A single tab promises other pages. The user clicks on it, nothing happens, and the row costs height. Take a panel until there is a second page.  Off by default: 9 findings in 23 sets of real source, all true, are too few to judge the rule.

Default: OFF, hint.

**Wrong**

```dfm
object OptionsForm: TOptionsForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object Pages: TPageControl
    Left = 8
    Top = 8
    Width = 300
    Height = 100
    Anchors = [akLeft, akTop, akRight, akBottom]
    object GeneralSheet: TTabSheet
      Caption = 'General'
    end
  end
end
```

**Right**

```dfm
object OptionsForm: TOptionsForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object GeneralPanel: TPanel
    Left = 8
    Top = 8
    Width = 300
    Height = 100
    Anchors = [akLeft, akTop, akRight, akBottom]
  end
end
```

## dfm-tabstop-off

Controls of a form cannot be reached with the keyboard: TabStop = False and no Alt key, one finding per form; lint-all only

The Tab key passes the button by, and it has no Alt key either. Who cannot use a mouse cannot print.  Off by default: 19 findings in 24 sets of real source are too few to judge the rule (19 read, 11 right and worth a change). The others are fields that the program fills, left out of the Tab order on purpose.

Default: OFF, hint.

**Wrong**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  object PrintButton: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Print'
    TabStop = False
    OnClick = PrintButtonClick
  end
end
```

**Right**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  object PrintButton: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Print'
    OnClick = PrintButtonClick
  end
end
```

## dfm-target-too-small

A button is smaller than 16 x 16 pixels at 96 dpi and hard to hit; lint-all only

A target of 12 pixels is hard to hit with a mouse and impossible with a finger.  Off by default: 5 findings in 24 sets of real source are too few to judge the rule (5 read, 5 right and worth a change).

Default: OFF, hint.

**Wrong**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  object NextButton: TSpeedButton
    Left = 8
    Top = 8
    Width = 12
    Height = 12
    Hint = 'Next order'
    OnClick = NextButtonClick
  end
end
```

**Right**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  object NextButton: TSpeedButton
    Left = 8
    Top = 8
    Width = 23
    Height = 22
    Hint = 'Next order'
    OnClick = NextButtonClick
  end
end
```

## dfm-text-cut

The text of a label or static text is wider or higher than the control, or an edit or data field is lower than a line of its font, so the user sees a part of it; lint-all only

The label was drawn for a shorter text or a smaller font. Nobody gets an error: the user reads "Delivery ad" and guesses the rest.

Default: OFF, hint.

**Wrong**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object DeliveryLabel: TLabel
    Left = 8
    Top = 8
    Width = 60
    Height = 13
    AutoSize = False
    Caption = 'Delivery address of the customer'
  end
end
```

**Right**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object DeliveryLabel: TLabel
    Left = 8
    Top = 8
    Width = 200
    Height = 13
    AutoSize = False
    Caption = 'Delivery address of the customer'
  end
end
```

## dfm-text-low-contrast

The colour of a text is so close to its background that it is hard to read: contrast below 3 : 1, below 4.5 : 1 for text of normal size when the form fixes both colours; lint-all only

Yellow on light grey is there, but nobody reads it. All 205 findings in 25 sets of real code were read: 183 (89 %) were right and worth a change, 24 of them white headings on the grey of Windows.

Default: ON, hint.

**Wrong**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Color = clBtnFace
  Font.Height = -11
  Font.Name = 'Tahoma'
  object OverdueLabel: TLabel
    Left = 8
    Top = 8
    Width = 80
    Height = 13
    Caption = 'Overdue'
    Font.Color = clYellow
    Font.Height = -11
    Font.Name = 'Tahoma'
    ParentFont = False
  end
end
```

**Right**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Color = clBtnFace
  Font.Height = -11
  Font.Name = 'Tahoma'
  object OverdueLabel: TLabel
    Left = 8
    Top = 8
    Width = 80
    Height = 13
    Caption = 'Overdue'
    Font.Color = clMaroon
    Font.Height = -11
    Font.Name = 'Tahoma'
    ParentFont = False
  end
end
```

## dfm-window-too-big

A window of fixed size does not fit on a screen of 1366 x 768; lint-all only

On the screen of the developer the window fits. On a notebook the row with OK and Cancel is below the edge of the screen, and the border cannot be moved.  Off by default: 12 findings in 23 sets of real source, all true, are too few to judge the rule.

Default: OFF, hint.

**Wrong**

```dfm
object ReportForm: TReportForm
  BorderStyle = bsDialog
  ClientHeight = 900
  ClientWidth = 700
  Font.Height = -11
  Font.Name = 'Tahoma'
  PixelsPerInch = 96
  Position = poScreenCenter
end
```

**Right**

```dfm
object ReportForm: TReportForm
  BorderStyle = bsSizeable
  ClientHeight = 900
  ClientWidth = 700
  Font.Height = -11
  Font.Name = 'Tahoma'
  PixelsPerInch = 96
  Position = poScreenCenter
end
```

## font-not-allowed

A form or code sets a font that is not in the list "allowed\_fonts" of drag-lint-lint.json; without this list the rule reports nothing

The program was moved to one font. This form came over from the old version later and still has the old one, so it looks like part of another program.  The list is the setting `allowed_fonts` in drag-lint-lint.json: a name or a list of names, a `*` at the end is any rest. Without the list the rule reports nothing.  Off by default: only you know the list. With a usual list for each of six sets of real source, 34 findings were read and 31 were right. The others were a font of signs, which belongs on the list, and a font the user can choose. Checked with this lint configuration: `{"allowed_fonts": ["Inter Variable Text"]}`.

Default: OFF, warning.

**Wrong**

```dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  Font.Height = -12
  Font.Name = 'Inter Variable Text'
  object TotalLabel: TLabel
    Caption = 'Total'
    Font.Height = -16
    Font.Name = 'Tahoma'
    ParentFont = False
  end
end
```

**Right**

```dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  Font.Height = -12
  Font.Name = 'Inter Variable Text'
  object TotalLabel: TLabel
    Caption = 'Total'
    Font.Height = -16
    Font.Name = 'Inter Variable Text'
    ParentFont = False
  end
end
```

## font-not-made-for-size

A font made for headings at the size of a text, one made for small texts in a large size, or a light font so small that its strokes turn grey; lint-all only

Segoe UI Variable has three fonts: Small, Text and Display. Display is drawn for headings: in 10 points its fine strokes turn grey.

Default: OFF, hint.

**Wrong**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  PixelsPerInch = 96
  object NameLabel: TLabel
    Left = 8
    Top = 8
    Width = 90
    Height = 16
    Caption = 'Customer'
    Font.Height = -13
    Font.Name = 'Segoe UI Variable Display'
    ParentFont = False
  end
end
```

**Right**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  PixelsPerInch = 96
  object NameLabel: TLabel
    Left = 8
    Top = 8
    Width = 90
    Height = 16
    Caption = 'Customer'
    Font.Height = -13
    Font.Name = 'Segoe UI Variable Text'
    ParentFont = False
  end
end
```

## font-not-on-this-pc

A form names a font that is not on this PC, so Windows draws another one and the developer does not see the real form: one finding per font; the result depends on the PC, so leave it off on a build server; lint-all only

A colleague chose the font of the company. It is not on this PC, so Windows shows Arial, and the form that is changed and saved here stores widths of Arial.

Default: OFF, hint.

**Wrong**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  PixelsPerInch = 96
  object NameLabel: TLabel
    Left = 8
    Top = 8
    Width = 90
    Height = 16
    Caption = 'Customer'
    Font.Height = -11
    Font.Name = 'Example Company Sans'
    ParentFont = False
  end
end
```

**Right**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  PixelsPerInch = 96
  object NameLabel: TLabel
    Left = 8
    Top = 8
    Width = 90
    Height = 16
    Caption = 'Customer'
    Font.Height = -11
    Font.Name = 'Tahoma'
    ParentFont = False
  end
end
```

## font-size-not-in-font

A form uses a bitmap font (MS Sans Serif, Small Fonts, Courier) in a size the font does not have: Windows takes another size or enlarges the letters; lint-all only

MS Sans Serif holds pictures of its letters in 8, 10, 12, 14, 18 and 24 points. For 16 points Windows enlarges smaller ones, and the title of the form has steps like a staircase.

Default: OFF, hint.

**Wrong**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  PixelsPerInch = 96
  object NameLabel: TLabel
    Left = 8
    Top = 8
    Width = 90
    Height = 16
    Caption = 'Customer'
    Font.Height = -21
    Font.Name = 'MS Sans Serif'
    ParentFont = False
  end
end
```

**Right**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  PixelsPerInch = 96
  object NameLabel: TLabel
    Left = 8
    Top = 8
    Width = 90
    Height = 16
    Caption = 'Customer'
    Font.Height = -21
    Font.Name = 'Tahoma'
    ParentFont = False
  end
end
```

## font-too-small-to-read

The small letters of a font are lower than those of Tahoma 8 in the size a form or code gives it (Calibri 8, Courier New 8, Tahoma 7): one finding per form, font and size, with the size that reaches them; lint-all only

Calibri looks right in 8 points in the designer of a large screen. On a usual one its small letters are 5 pixels high, as those of Tahoma in 7 points, and the user bends forward.

Default: OFF, hint.

**Wrong**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  PixelsPerInch = 96
  object NameLabel: TLabel
    Left = 8
    Top = 8
    Width = 90
    Height = 16
    Caption = 'Customer'
    Font.Height = -11
    Font.Name = 'Calibri'
    ParentFont = False
  end
end
```

**Right**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  PixelsPerInch = 96
  object NameLabel: TLabel
    Left = 8
    Top = 8
    Width = 90
    Height = 16
    Caption = 'Customer'
    Font.Height = -12
    Font.Name = 'Calibri'
    ParentFont = False
  end
end
```

## label-accelerator-without-focuscontrol

A label caption has an accelerator (&Name) but no FocusControl -- Alt+letter does nothing

The underlined letter promises a shortcut. Without FocusControl pressing it does nothing.

Default: ON, info.

**Wrong**

```pascal
unit Ex_label_accelerator_without_focuscontrol;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TSearch = class(TForm)
    lblName: TLabel;
    edtName: TEdit;
    procedure edtNameChange(Sender: TObject);
  end;

var
  Search: TSearch;

implementation

{$R *.dfm}

procedure TSearch.edtNameChange(Sender: TObject);
begin
  Caption := edtName.Text;
end;

end.
```

```dfm
object Search: TSearch
  object lblName: TLabel
    Caption = '&Name'
  end
  object edtName: TEdit
    OnChange = edtNameChange
  end
end
```

**Right**

```pascal
unit Ex_label_accelerator_without_focuscontrol;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TSearch = class(TForm)
    lblName: TLabel;
    edtName: TEdit;
    procedure edtNameChange(Sender: TObject);
  end;

var
  Search: TSearch;

implementation

{$R *.dfm}

procedure TSearch.edtNameChange(Sender: TObject);
begin
  Caption := edtName.Text;
end;

end.
```

```dfm
object Search: TSearch
  object lblName: TLabel
    Caption = '&Name'
    FocusControl = edtName
  end
  object edtName: TEdit
    OnChange = edtNameChange
  end
end
```

## message-box-in-loop

A message box in a loop: the user has to close one per pass; lint-all only

With 300 names without a value the user closes 300 boxes, one after the other, and cannot stop it.

Default: ON, hint. The code uses `System.SysUtils, System.Classes, Vcl.Dialogs`.

**Wrong**

```pascal
procedure CheckNames(ANames: TStrings);
var
  I: Integer;
begin
  for I := 0 to ANames.Count - 1 do
    if ANames[I] = '' then
      ShowMessage('Line ' + IntToStr(I + 1) + ' has no name.');
end;
```

**Right**

```pascal
procedure CheckNames(ANames: TStrings);
var
  I: Integer;
  LFaults: TStringList;
begin
  LFaults := TStringList.Create;
  try
    for I := 0 to ANames.Count - 1 do
      if ANames[I] = '' then
        LFaults.Add('Line ' + IntToStr(I + 1) + ' has no name.');
    if LFaults.Count > 0 then
      ShowMessage(LFaults.Text);
  finally
    LFaults.Free;
  end;
end;
```

## msg-destructive-default

A message box asks before something is deleted or overwritten, and Enter answers Yes; lint-all only

Without another word in the call, Enter answers Yes. Who presses Enter by habit has deleted the order.  On by default. In 25 sets of real source 56 findings; 56 were read, 53 of them were right and worth a change.

Default: ON, hint. The code uses `System.SysUtils, System.Classes, System.UITypes, Vcl.Dialogs`.

**Wrong**

```pascal
procedure DeleteOrder(AOrders: TStrings; AIndex: Integer);
begin
  if MessageDlg('Delete the order?', mtWarning, [mbYes, mbNo], 0) = mrYes then
    AOrders.Delete(AIndex);
end;
```

**Right**

```pascal
procedure DeleteOrder(AOrders: TStrings; AIndex: Integer);
begin
  if MessageDlg('Delete the order?', mtWarning, [mbYes, mbNo], 0, mbNo) = mrYes then
    AOrders.Delete(AIndex);
end;
```

## msg-icon

The icon of a message box contradicts its text: a failure with the icon for information, a success as an error; lint-all only

The blue i says that all is well, so the user closes the box without reading it. The order was not loaded, and somebody notices it a day later.  Off by default: 19 findings in 23 sets of real source, all true, are too few to judge the rule.

Default: OFF, hint. The code uses `Vcl.Dialogs, System.UITypes`.

**Wrong**

```pascal
procedure ReportMissing(const AFileName: string);
begin
  MessageDlg('Cannot open the file ' + AFileName, mtInformation, [mbOK], 0);
end;
```

**Right**

```pascal
procedure ReportMissing(const AFileName: string);
begin
  MessageDlg('Cannot open the file ' + AFileName, mtError, [mbOK], 0);
end;
```

## msg-ok-cancel-question

A message box asks a question and offers OK and Cancel instead of Yes and No; lint-all only

A question for yes or no, and the buttons are OK and Cancel. Does Cancel mean "do not sort" or "stop everything"?  On by default. In 25 sets of real source 44 findings; 44 were read, 42 of them were right and worth a change.

Default: ON, hint. The code uses `System.SysUtils, System.Classes, System.UITypes, Vcl.Dialogs`.

**Wrong**

```pascal
procedure SortOrders(AOrders: TStringList);
begin
  if MessageDlg('Sort the orders by number?', mtConfirmation, [mbOK, mbCancel], 0) = mrOk then
    AOrders.Sort;
end;
```

**Right**

```pascal
procedure SortOrders(AOrders: TStringList);
begin
  if MessageDlg('Sort the orders by number?', mtConfirmation, [mbYes, mbNo], 0) = mrYes then
    AOrders.Sort;
end;
```

## msg-question-buttons

The buttons of a message box do not fit its text: a statement with Yes and No, or Yes and Cancel without No; lint-all only

The text tells something, and the user has to answer Yes or No. He cannot know what Yes does.  Off by default: 12 findings in 24 sets of real source are too few to judge the rule (12 read, 12 right and worth a change).

Default: OFF, hint. The code uses `System.SysUtils, System.Classes, System.UITypes, Vcl.Dialogs`.

**Wrong**

```pascal
procedure SaveOrders(AOrders: TStrings; const AFileName: string);
begin
  if MessageDlg('The list was changed.', mtConfirmation, [mbYes, mbNo], 0) = mrYes then
    AOrders.SaveToFile(AFileName, TEncoding.UTF8);
end;
```

**Right**

```pascal
procedure SaveOrders(AOrders: TStrings; const AFileName: string);
begin
  if MessageDlg('The list was changed. Save it?', mtConfirmation, [mbYes, mbNo], 0) = mrYes then
    AOrders.SaveToFile(AFileName, TEncoding.UTF8);
end;
```

## msg-wording

A message shouts (capital letters, several exclamation marks) or frightens (illegal, fatal, abort); lint-all only

The user typed a zero, and the program speaks of something illegal. Say what is wrong and what helps, in a normal voice.  Off by default: 25 findings in 23 sets of real source were read, about 20 are right. The wording of a message is partly taste.

Default: OFF, hint. The code uses `Vcl.Dialogs`.

**Wrong**

```pascal
procedure CheckAmount(AAmount: Integer);
begin
  if AAmount < 1 then
    ShowMessage('Illegal amount!!');
end;
```

**Right**

```pascal
procedure CheckAmount(AAmount: Integer);
begin
  if AAmount < 1 then
    ShowMessage('The amount must be 1 or more.');
end;
```

## paint-colour-half-pair

An owner-draw or custom-draw handler sets a fixed background and leaves the text colour to the control, or the reverse: with a dark style or skin the text cannot be read

With a dark style the control prepares a white text colour; the handler puts yellow behind it, and the line cannot be read.

Default: OFF, hint. The code uses `System.Types, Vcl.Controls, Vcl.Graphics, Vcl.Forms, Vcl.StdCtrls`.

**Wrong**

```pascal
type
  TOrderForm = class(TForm)
    OrderList: TListBox;
    procedure OrderListDrawItem(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
  end;

procedure TOrderForm.OrderListDrawItem(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
begin
  OrderList.Canvas.Brush.Color:= clYellow;
  OrderList.Canvas.TextRect(Rect, Rect.Left, Rect.Top, OrderList.Items[Index]);
end;
```

**Right**

```pascal
type
  TOrderForm = class(TForm)
    OrderList: TListBox;
    procedure OrderListDrawItem(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
  end;

procedure TOrderForm.OrderListDrawItem(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
begin
  OrderList.Canvas.Brush.Color:= clYellow;
  OrderList.Canvas.Font.Color:= clBlack;
  OrderList.Canvas.TextRect(Rect, Rect.Left, Rect.Top, OrderList.Items[Index]);
end;
```

## paint-colour-not-styled

A program with a VCL style paints with a system colour (clWindow, clBtnFace) without StyleServices.GetSystemColor: Windows gives its own colour, not the one of the style

clWindow is the colour of Windows. Under a dark style the badge is a white box between dark controls.

Default: OFF, hint.

**Wrong**

```pascal
program Demo;

uses
  Vcl.Forms,
  Vcl.Themes,
  Vcl.Styles,
  Badges in 'Badges.pas';

begin
  TStyleManager.TrySetStyle('Windows Modern Dark');
  Application.Run;
end.
```

```pascal
unit Badges;

interface

uses
  Vcl.Controls;

type
  TBadge = class(TCustomControl)
  protected
    procedure Paint; override;
  end;

implementation

uses
  Vcl.Graphics, Vcl.Themes;

procedure TBadge.Paint;
begin
  Canvas.Brush.Color:= clWindow;
  Canvas.FillRect(ClientRect);
end;

end.
```

```text
<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
  <PropertyGroup>
    <MainSource>Demo.dpr</MainSource>
    <Custom_Styles>&quot;Windows Modern Dark|VCLSTYLE|$(BDSCOMMONDIR)\Styles\WindowsModernDark.vsf&quot;</Custom_Styles>
  </PropertyGroup>
  <ItemGroup>
    <DCCReference Include="Badges.pas"/>
  </ItemGroup>
</Project>
```

**Right**

```pascal
program Demo;

uses
  Vcl.Forms,
  Vcl.Themes,
  Vcl.Styles,
  Badges in 'Badges.pas';

begin
  TStyleManager.TrySetStyle('Windows Modern Dark');
  Application.Run;
end.
```

```pascal
unit Badges;

interface

uses
  Vcl.Controls;

type
  TBadge = class(TCustomControl)
  protected
    procedure Paint; override;
  end;

implementation

uses
  Vcl.Graphics, Vcl.Themes;

procedure TBadge.Paint;
begin
  Canvas.Brush.Color:= StyleServices.GetSystemColor(clWindow);
  Canvas.FillRect(ClientRect);
end;

end.
```

```text
<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
  <PropertyGroup>
    <MainSource>Demo.dpr</MainSource>
    <Custom_Styles>&quot;Windows Modern Dark|VCLSTYLE|$(BDSCOMMONDIR)\Styles\WindowsModernDark.vsf&quot;</Custom_Styles>
  </PropertyGroup>
  <ItemGroup>
    <DCCReference Include="Badges.pas"/>
  </ItemGroup>
</Project>
```

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
