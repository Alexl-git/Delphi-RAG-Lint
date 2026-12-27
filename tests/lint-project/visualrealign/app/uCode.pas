unit uCode;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.DBCtrls, Vcl.DBCGrids, cxLabel;

type
  TCodeForm = class(TForm)
    HitCode: TLabel;
    EdCode: TEdit;
    procedure Arrange;
  end;

var
  CodeForm: TCodeForm;

implementation

{$R *.dfm}

procedure TCodeForm.Arrange;
begin
  EdCode.Left:= 80;
end;

end.
