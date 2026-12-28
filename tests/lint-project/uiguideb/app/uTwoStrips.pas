unit uTwoStrips;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.Dialogs, Vcl.Menus, Vcl.ActnList, uStrip;

type
  TTwoStrips = class(TForm)
    Upper: TStrip;
    Lower: TStrip;
  end;

var
  TwoStrips: TTwoStrips;

implementation

{$R *.dfm}

end.
