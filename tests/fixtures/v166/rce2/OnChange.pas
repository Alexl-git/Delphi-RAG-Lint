unit OnChange;

interface

uses
  System.SysUtils, System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TOnChgFrm = class(TForm)
    Edit1: TEdit;
    Edit2: TEdit;
    Edit3: TEdit;
    Edit4: TEdit;
    Edit5: TEdit;
    Edit6: TEdit;
    Chk: TCheckBox;
    cxEdit7: TcxTextEdit;
    procedure Edit1Change(Sender: TObject);
    procedure Edit2Change(Sender: TObject);
    procedure Edit3Change(Sender: TObject);
    procedure Edit4Change(Sender: TObject);
    procedure Edit6Change(Sender: TObject);
    procedure ChkClick(Sender: TObject);
    procedure cxEdit7PropertiesChange(Sender: TObject);
  private
    FUpdating: Boolean;
  end;

var
  OnChgFrm: TOnChgFrm;

implementation

{$R *.dfm}

procedure TOnChgFrm.Edit1Change(Sender: TObject);
begin
  Edit1.Text := Trim(Edit1.Text);  // FIRE onchange-assigns-own-control
end;

procedure TOnChgFrm.Edit2Change(Sender: TObject);
begin
  if Edit2.Text <> Trim(Edit2.Text) then
    Edit2.Text := Trim(Edit2.Text);
end;

procedure TOnChgFrm.Edit3Change(Sender: TObject);
begin
  if FUpdating then
    Exit;
  FUpdating := True;
  try
    Edit3.Text := 'a';
  finally
    FUpdating := False;
  end;
end;

procedure TOnChgFrm.Edit4Change(Sender: TObject);
begin
  Edit5.Text := Edit4.Text;
end;

procedure TOnChgFrm.Edit6Change(Sender: TObject);
begin
  (Sender as TEdit).Text := 'z';  // FIRE onchange-assigns-own-control
end;

procedure TOnChgFrm.ChkClick(Sender: TObject);
begin
  Chk.Checked := not Chk.Checked;  // FIRE onchange-assigns-own-control
end;

procedure TOnChgFrm.cxEdit7PropertiesChange(Sender: TObject);
begin
  cxEdit7.Text := 'q';  // FIRE onchange-assigns-own-control
end;

end.
