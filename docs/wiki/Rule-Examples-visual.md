# Rule examples: visual

All groups: [Rule examples](Rule-Examples).

## dfm-accelerator-twice

Two controls in different containers of a form, or in a form and its ancestor or frame, answer to the same Alt key; siblings are reported by dfm-conflicting-accelerator; lint-all only

Alt+S reaches one of the two buttons. The user who wants to send saves instead, and nothing tells him.

Default: OFF, hint.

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

## dfm-control-outside-parent

A control reaches past the edge of its parent, or lies wholly outside it, on a side where the parent does not grow with the window, so the user never sees that part; lint-all only

The panel was made lower after the button was placed. Windows draws a control only inside its parent, and a panel with alTop does not become higher with the window, so the lower part of the button is never seen.

Default: OFF, hint.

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

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
