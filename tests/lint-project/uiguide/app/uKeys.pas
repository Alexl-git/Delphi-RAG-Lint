unit uKeys;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons, Vcl.Menus, Vcl.ActnList;

type
  TKeys = class(TForm)
    OkHelp: TButton;
    OkA: TButton;
    OkB: TButton;
    OkC: TButton;
    OkD: TButton;
    HitPrint: TButton;
  end;

var
  Keys: TKeys;

implementation

{$R *.dfm}

end.
