unit uOther;

interface

uses
  System.Classes, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Grids, uCode;

type
  TOtherForm = class(TForm)
    FixSender: TMemo;
    StaySender: TEdit;
    procedure Enter(Sender: TObject);
  end;

var
  OtherForm: TOtherForm;

implementation

{$R *.dfm}

procedure TOtherForm.Enter(Sender: TObject);
begin
  TEdit(Sender).Color:= clAqua;
  CodeForm.StayOther.Color:= clLime;
end;


end.
