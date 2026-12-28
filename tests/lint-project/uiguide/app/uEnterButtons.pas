unit uEnterButtons;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons, Vcl.Menus, Vcl.ActnList;

type
  TEnterButtons = class(TForm)
    OkOk: TButton;
    OkCancel: TButton;
  end;

var
  EnterButtons: TEnterButtons;

implementation

{$R *.dfm}

end.
