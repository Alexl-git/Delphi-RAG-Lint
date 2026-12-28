# Rule examples: visual

All groups: [Rule examples](Rule-Examples).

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

## dfm-caption-cut

The caption of a button, check box, radio button or group box is wider than the control allows; lint-all only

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

A form stores colours that do not follow the colours of Windows: one finding per form with the counts; lint-all only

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

## dfm-control-outside-parent

A control reaches past the edge of its parent, or lies wholly outside it, on a side where the parent does not grow with the window, so the user never sees that part; lint-all only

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

Default: OFF, hint.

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

Default: OFF, hint.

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

The text of a label or static text is wider or higher than the control, so the user sees a part of it; lint-all only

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

The colour of a text is so close to its background that it is hard to read (contrast below 3 : 1); lint-all only

Yellow on light grey is there, but nobody reads it.

Default: OFF, hint.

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

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
