unit uSettingsForm;

/// <summary>Dialog for the settings.</summary>

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  uSettings;

type
  /// <summary>Company name, tax rate and automatic saving.</summary>
  TfrmSettings = class(TForm)
    lblCompany: TLabel;
    edtCompany: TEdit;
    lblVat: TLabel;
    edtVat: TEdit;
    lblAutoSave: TLabel;
    edtAutoSave: TEdit;
    btnOK: TButton;
    btnCancel: TButton;
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
  public
    /// <summary>Shows the dialog and writes the values back on OK.</summary>
    /// <param name="AOwner">Parent form.</param>
    /// <param name="ASettings">The settings to edit.</param>
    /// <returns>True when the user pressed OK.</returns>
    class function Execute(AOwner: TComponent; ASettings: TSettings): Boolean;
  end;

implementation

{$R *.dfm}

uses
  System.SysUtils,
  Vcl.Dialogs;

class function TfrmSettings.Execute(AOwner: TComponent; ASettings: TSettings): Boolean;
var
  Dialog: TfrmSettings;
begin
  Dialog := TfrmSettings.Create(AOwner);
  try
    Dialog.edtCompany.Text := ASettings.CompanyName;
    Dialog.edtVat.Text := FloatToStr(ASettings.VatPercent);
    Dialog.edtAutoSave.Text := IntToStr(ASettings.AutoSaveMinutes);
    Result := Dialog.ShowModal = mrOk;
    if not Result then
      Exit;
    ASettings.CompanyName := Trim(Dialog.edtCompany.Text);
    ASettings.VatPercent := StrToFloat(Dialog.edtVat.Text);
    ASettings.AutoSaveMinutes := StrToInt(Dialog.edtAutoSave.Text);
  finally
    Dialog.Free;
  end;
end;

procedure TfrmSettings.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
var
  Rate: Double;
  Minutes: Integer;
begin
  if ModalResult <> mrOk then
    Exit;
  if not TryStrToFloat(edtVat.Text, Rate) or not TryStrToInt(edtAutoSave.Text, Minutes) or (Minutes < 0) then
  begin
    ShowMessage('Tax rate and minutes must be numbers.');
    CanClose := False;
  end;
end;

end.
