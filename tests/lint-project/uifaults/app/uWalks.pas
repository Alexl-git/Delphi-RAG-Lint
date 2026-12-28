unit uWalks;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.Buttons, Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.Menus, Vcl.Grids;

type
  TWalksForm = class(TForm)
    OkWalked: TButton;
    procedure WalkedClick(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TWalksForm.WalkedClick(Sender: TObject);
var
  I: Integer;
begin
  for I := 0 to ControlCount - 1 do
    Controls[I].Enabled := True;
end;

end.
