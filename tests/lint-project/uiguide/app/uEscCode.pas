unit uEscCode;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons, Vcl.Menus, Vcl.ActnList;

type
  TEscCode = class(TForm)
    OkClose: TButton;
    procedure FormCreate(Sender: TObject);
  end;

var
  EscCode: TEscCode;

implementation

{$R *.dfm}

procedure TEscCode.FormCreate(Sender: TObject);
begin
  OkClose.Cancel:= True;
end;

end.
