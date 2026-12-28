unit uKeepDefault;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons, Vcl.Menus, Vcl.ActnList;

type
  TKeepDefault = class(TForm)
    OkDelete: TButton;
    OkKeep: TButton;
  end;

var
  KeepDefault: TKeepDefault;

implementation

{$R *.dfm}

end.
