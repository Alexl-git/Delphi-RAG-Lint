# Rule examples: visual

All groups: [Rule examples](Rule-Examples).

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

## dfm-command-no-ellipsis

A command starts by asking for a file, colour or printer, and its caption has no ellipsis; lint-all only

The user wants to look first and does not dare to press Export, because nothing says that a file name comes next and that Cancel is still possible. The three dots say it.

Default: OFF, hint.

**Wrong**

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

**Right**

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

## dfm-dialog-position

A dialog opens at a fixed point of the screen instead of over its owner; lint-all only

The program runs on the right screen, and its question appears on the left one, where the form stood in the designer. The user sees a program that does not answer.

Default: ON, hint.

**Wrong**

```pascal
unit NameForms;

interface

uses
  System.Classes, Vcl.Controls, Vcl.StdCtrls, Vcl.Forms;

type
  TNameForm = class(TForm)
    NameEdit: TEdit;
    OkButton: TButton;
  public
    class function Ask: Boolean; static;
  end;

implementation

{$R *.dfm}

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
end
```

**Right**

```pascal
unit NameForms;

interface

uses
  System.Classes, Vcl.Controls, Vcl.StdCtrls, Vcl.Forms;

type
  TNameForm = class(TForm)
    NameEdit: TEdit;
    OkButton: TButton;
  public
    class function Ask: Boolean; static;
  end;

implementation

{$R *.dfm}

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

Two dots look like a full stop too many. Next to Open... and Print... the user sees that somebody did not look at the menu again.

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
  end
end
```

## dfm-hint-too-long

A hint has more than 25 words; lint-all only

The VCL hides a hint after 2.5 seconds. The user is in the middle of the second line when the text goes away, and has to move the mouse out and in again.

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
    ShowHint = True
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

## dfm-radio-count

A single radio button, or more than seven in one group; lint-all only

Nine round buttons fill the window, and the eye has to go through all of them. A list takes one line and grows without a new layout.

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
  end
end
```

## dfm-shortcut-alt-letter

A shortcut Alt and a letter takes the key away from a menu or control with that underlined letter; lint-all only

Alt+F opens the File menu in every program. Here it starts the filter, because a shortcut comes before the underlined letter, and who works with the keyboard cannot open the menu.

Default: OFF, hint.

**Wrong**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object Actions: TActionList
    object FilterAction: TAction
      Caption = 'Filter'
      ShortCut = 32838
    end
  end
  object MainMenu: TMainMenu
    object FileMenu: TMenuItem
      Caption = '&File'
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
  object Actions: TActionList
    object FilterAction: TAction
      Caption = 'Filter'
      ShortCut = 24646
    end
  end
  object MainMenu: TMainMenu
    object FileMenu: TMenuItem
      Caption = '&File'
    end
  end
end
```

## dfm-shortcut-known-key

A shortcut everybody knows, Ctrl+C or Ctrl+S, does something else; lint-all only

The hand presses Ctrl+P to print, and the transfer stops. Keys that mean the same in every program are pressed without thinking.

Default: OFF, hint.

**Wrong**

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object Actions: TActionList
    object PauseAction: TAction
      Caption = 'Pause'
      ShortCut = 16464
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
  object Actions: TActionList
    object PauseAction: TAction
      Caption = 'Pause'
      ShortCut = 24656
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

## dfm-tabs-single

A page control has a single tab, and no code adds another; lint-all only

A single tab promises other pages. The user clicks on it, nothing happens, and the row costs height. Take a panel until there is a second page.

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

## dfm-window-too-big

A window of fixed size does not fit on a screen of 1366 x 768; lint-all only

On the screen of the developer the window fits. On a notebook the row with OK and Cancel is below the edge of the screen, and the border cannot be moved.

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

## msg-icon

The icon of a message box contradicts its text: a failure with the icon for information, a success as an error; lint-all only

The blue i says that all is well, so the user closes the box without reading it. The order was not loaded, and somebody notices it a day later.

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

## msg-wording

A message shouts (capital letters, several exclamation marks) or frightens (illegal, fatal, abort); lint-all only

The user typed a zero, and the program speaks of something illegal. Say what is wrong and what helps, in a normal voice.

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

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
