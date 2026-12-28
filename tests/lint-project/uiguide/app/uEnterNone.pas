unit uEnterNone;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons, Vcl.Menus, Vcl.ActnList;

type
  TEnterNone = class(TForm)
    HitOk: TButton;
    OkCancel: TButton;
    OkName: TEdit;
  end;

var
  EnterNone: TEnterNone;

implementation

{$R *.dfm}

end.
