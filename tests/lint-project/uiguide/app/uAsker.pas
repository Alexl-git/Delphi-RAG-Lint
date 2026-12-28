unit uAsker;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons, Vcl.Menus, Vcl.ActnList, uEscAsked;

type
  TAsker = class(TForm)
    OkClose: TButton;
    procedure FormCreate(Sender: TObject);
  end;

var
  Asker: TAsker;

implementation

{$R *.dfm}

procedure TAsker.FormCreate(Sender: TObject);
begin
  if EscAsked.ShowModal = 1 then
    Tag:= 1;
end;

end.
