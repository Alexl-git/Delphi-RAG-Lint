unit uOther;

interface

uses
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls;

type
  TOtherForm = class(TForm)
    HitNamesake: TLabel;
  end;

var
  OtherForm: TOtherForm;

procedure Prepare;

implementation

uses
  uText;

{$R *.dfm}

procedure Prepare;
begin
  OtherForm.HitNamesake.Caption := 'the label of this form, not that of the others';
  TextForm.OkFromOther.Caption := ParamStr(1);
end;

end.
