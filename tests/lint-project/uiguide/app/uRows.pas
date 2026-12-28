unit uRows;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons, Vcl.Menus, Vcl.ActnList;

type
  TRows = class(TForm)
    HitLeft: TButton;
    OkRight: TButton;
    OkOne: TButton;
    OkTwo: TButton;
    OkThree: TButton;
    OkClose: TButton;
    OkApply: TButton;
    OkLow: TButton;
    HitHigh: TButton;
    OkFar: TButton;
  end;

var
  Rows: TRows;

implementation

{$R *.dfm}

end.
