---
rule: findcomponent-name-not-on-form
scope: project
---

# findcomponent-name-not-on-form

The dividing lines went off the form in a clean-up. Their names stayed in the list, FindComponent returns nil for them, and the first click on that part of the form is an access violation.

Off by default: 13 sets of real source gave no finding; the forms of one program just after such a clean-up gave 16, all true. One program is too few to switch a rule on for everybody.

## Wrong

```pascal Settings.Form.pas
unit Settings.Form;

interface

uses
  System.Classes, Vcl.Controls, Vcl.ExtCtrls, Vcl.Forms, Vcl.StdCtrls;

type
  TSettingsForm = class(TForm)
    PrinterHeading: TLabel;
    FontHeading: TLabel;
  private
    procedure ShowHeading(AHeading: TLabel);
  public
    procedure ShowPart(AIndex: Integer);
  end;

implementation

{$R *.dfm}

const
  Headings: array[0..2] of string = ('PrinterHeading', 'FontHeading', 'BorderBevel');

procedure TSettingsForm.ShowHeading(AHeading: TLabel);
begin
  AHeading.Visible := True;
end;

procedure TSettingsForm.ShowPart(AIndex: Integer);
begin
  ShowHeading(FindComponent(Headings[AIndex]) as TLabel);
end;

end.
```

```dfm Settings.Form.dfm
object SettingsForm: TSettingsForm
  Caption = 'Settings'
  object PrinterHeading: TLabel
    Left = 8
    Top = 8
    Width = 60
    Height = 13
    Caption = 'Printer'
  end
  object FontHeading: TLabel
    Left = 8
    Top = 40
    Width = 60
    Height = 13
    Caption = 'Font'
  end
end
```

## Right

```pascal Settings.Form.pas
unit Settings.Form;

interface

uses
  System.Classes, Vcl.Controls, Vcl.ExtCtrls, Vcl.Forms, Vcl.StdCtrls;

type
  TSettingsForm = class(TForm)
    PrinterHeading: TLabel;
    FontHeading: TLabel;
  private
    procedure ShowHeading(AHeading: TLabel);
  public
    procedure ShowPart(AIndex: Integer);
  end;

implementation

{$R *.dfm}

const
  Headings: array[0..1] of string = ('PrinterHeading', 'FontHeading');

procedure TSettingsForm.ShowHeading(AHeading: TLabel);
begin
  AHeading.Visible := True;
end;

procedure TSettingsForm.ShowPart(AIndex: Integer);
begin
  ShowHeading(FindComponent(Headings[AIndex]) as TLabel);
end;

end.
```

```dfm Settings.Form.dfm
object SettingsForm: TSettingsForm
  Caption = 'Settings'
  object PrinterHeading: TLabel
    Left = 8
    Top = 8
    Width = 60
    Height = 13
    Caption = 'Printer'
  end
  object FontHeading: TLabel
    Left = 8
    Top = 40
    Width = 60
    Height = 13
    Caption = 'Font'
  end
end
```
