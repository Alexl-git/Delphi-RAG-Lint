unit uNoKeys;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons, Vcl.Menus, Vcl.ActnList;

type
  TNoKeys = class(TForm)
    OkA: TButton;
    OkB: TButton;
    OkC: TButton;
  end;

var
  NoKeys: TNoKeys;

implementation

{$R *.dfm}

end.
