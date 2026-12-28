unit uEscKey;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons, Vcl.Menus, Vcl.ActnList;

type
  TEscKey = class(TForm)
    OkClose: TButton;
    procedure FormKeyPress(Sender: TObject; var Key: Char);
  end;

var
  EscKey: TEscKey;

implementation

{$R *.dfm}

procedure TEscKey.FormKeyPress(Sender: TObject; var Key: Char);
begin
  if Key = #27 then
    Close;
end;

end.
