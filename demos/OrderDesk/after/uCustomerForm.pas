unit uCustomerForm;

/// <summary>Dialog for one customer.</summary>

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  uCustomers;

type
  /// <summary>Edits name, address, price class and credit limit.</summary>
  TfrmCustomer = class(TForm)
    lblName: TLabel;
    edtName: TEdit;
    lblCity: TLabel;
    edtCity: TEdit;
    lblEmail: TLabel;
    edtEmail: TEdit;
    lblGrade: TLabel;
    cboGrade: TComboBox;
    lblCredit: TLabel;
    edtCredit: TEdit;
    btnOK: TButton;
    btnCancel: TButton;
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
  public
    /// <summary>Shows the dialog and writes the values back on OK.</summary>
    /// <param name="AOwner">Parent form.</param>
    /// <param name="ACustomer">The customer to edit.</param>
    /// <returns>True when the user pressed OK.</returns>
    class function Execute(AOwner: TComponent; ACustomer: TCustomer): Boolean;
  end;

implementation

{$R *.dfm}

uses
  System.SysUtils,
  Vcl.Dialogs,
  uModelTypes;

class function TfrmCustomer.Execute(AOwner: TComponent; ACustomer: TCustomer): Boolean;
var
  Dialog: TfrmCustomer;
begin
  Dialog := TfrmCustomer.Create(AOwner);
  try
    Dialog.edtName.Text := ACustomer.Name;
    Dialog.edtCity.Text := ACustomer.City;
    Dialog.edtEmail.Text := ACustomer.Email;
    Dialog.cboGrade.ItemIndex := Ord(ACustomer.Grade);
    Dialog.edtCredit.Text := CurrToStr(ACustomer.CreditLimit);
    Result := Dialog.ShowModal = mrOk;
    if not Result then
      Exit;
    ACustomer.Name := Trim(Dialog.edtName.Text);
    ACustomer.City := Trim(Dialog.edtCity.Text);
    ACustomer.Email := Trim(Dialog.edtEmail.Text);
    ACustomer.Grade := TCustomerGrade(Dialog.cboGrade.ItemIndex);
    ACustomer.CreditLimit := StrToCurr(Dialog.edtCredit.Text);
  finally
    Dialog.Free;
  end;
end;

procedure TfrmCustomer.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
var
  Credit: Currency;
begin
  if ModalResult <> mrOk then
    Exit;
  if Trim(edtName.Text) = '' then
  begin
    ShowMessage('Please enter a name.');
    CanClose := False;
  end
  else if not TryStrToCurr(edtCredit.Text, Credit) then
  begin
    ShowMessage('The credit limit is not a number.');
    CanClose := False;
  end;
end;

end.
