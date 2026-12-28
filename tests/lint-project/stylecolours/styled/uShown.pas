unit uShown;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Grids;

type
  TShownForm = class(TForm)
    HitCombo: TComboBox;
    LostCells: TStringGrid;
    OkShownFont: TEdit;
  end;

implementation

{$R *.dfm}

end.
