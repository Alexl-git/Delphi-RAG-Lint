unit uGrid;

{ The grid is 300 high, one of its panels 100. }

interface

uses
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.DBCGrids;

type
  TGridForm = class(TForm)
    Grid: TDBCtrlGrid;
    HitPanelLow: TEdit;
    HitPanelWide: TEdit;
    OkInPanel: TEdit;
    Usual: TDBCtrlGrid;
    HitUsual: TEdit;
    OkUsual: TEdit;
  end;

var
  GridForm: TGridForm;

implementation

{$R *.dfm}


end.
