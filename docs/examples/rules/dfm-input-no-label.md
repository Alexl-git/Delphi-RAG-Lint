---
rule: dfm-input-no-label
scope: project
library: yes
---

# dfm-input-no-label

The second field stands alone. Only the programmer knows that it is for the city.

Off by default: of 20 findings read in real source 5 were right and worth a change. The others are fields that the row, the column or the control beside them explains, and forms of demos.

## Wrong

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

## Right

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
