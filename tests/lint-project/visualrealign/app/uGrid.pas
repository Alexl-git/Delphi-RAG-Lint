unit uGrid;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.DBCtrls, Vcl.DBCGrids, cxLabel;

type
  TGridForm = class(TForm)
    Grid: TDBCtrlGrid;
    HitGrid: TLabel;
    EdGrid: TDBEdit;
  end;

var
  GridForm: TGridForm;

implementation

{$R *.dfm}

end.
