unit uSmall;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons, Vcl.Menus, Vcl.ActnList;

type
  TSmall = class(TForm)
    HitTiny: TSpeedButton;
    OkKey: TSpeedButton;
    OkUsual: TSpeedButton;
    HitFont: TLabel;
    OkFont: TLabel;
  end;

var
  Small: TSmall;

implementation

{$R *.dfm}

end.
