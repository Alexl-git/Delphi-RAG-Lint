unit uPlaceMoved;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.Buttons, Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.Menus, Vcl.Grids;

type
  TMovedForm = class(TForm)

    procedure FormCreate(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TMovedForm.FormCreate(Sender: TObject);
begin
  Left := 10;
end;

end.
