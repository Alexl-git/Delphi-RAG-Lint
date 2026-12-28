unit uErase;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons, Vcl.Menus, Vcl.ActnList;

type
  TErase = class(TForm)
    HitDelete: TButton;
    OkKeep: TButton;
  end;

var
  Erase: TErase;

implementation

{$R *.dfm}

end.
