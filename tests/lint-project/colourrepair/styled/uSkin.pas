unit uSkin;

interface

uses
  System.Classes, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Grids;

type
  TSkinForm = class(TForm)
    StaySkin: TEdit;
    HiddenSkin: TEdit;
    procedure Fill;
  end;

var
  SkinForm: TSkinForm;

implementation

{$R *.dfm}

procedure TSkinForm.Fill;
begin
  HiddenSkin.Color:= clWhite;
  HiddenSkin.Font.Color:= clBlack;
end;

end.
