unit uSkin;

interface

uses
  System.Classes, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Grids;

type
  TSkinForm = class(TForm)
    StaySkin: TEdit;
    HiddenSkin: TEdit;
  end;

var
  SkinForm: TSkinForm;

implementation

{$R *.dfm}


end.
