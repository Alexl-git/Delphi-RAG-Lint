unit uEnterTwice;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons, Vcl.Menus, Vcl.ActnList;

type
  TEnterTwice = class(TForm)
    OkFirst: TButton;
    HitSecond: TButton;
    OkThird: TButton;
  end;

var
  EnterTwice: TEnterTwice;

implementation

{$R *.dfm}

end.
