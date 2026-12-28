# Rule examples: visual

All groups: [Rule examples](Rule-Examples).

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

The colour of a text is so close to its background that it is hard to read: contrast below 3 : 1, below 4.5 : 1 for text of normal size when the form fixes both colours; lint-all only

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
