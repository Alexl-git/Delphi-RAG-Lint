unit uShown;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Grids;

type
  TShownForm = class(TForm)
    OkListCombo: TComboBox;
    HitCombo: TComboBox;
    OkThemedCells: TStringGrid;
    HitCells: TStringGrid;
    HitChecks: TPanel;
    InsideCheck: TCheckBox;
  end;

implementation

{$R *.dfm}

end.
