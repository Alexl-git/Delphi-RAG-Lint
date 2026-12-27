unit uMoves;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.DBCtrls, Vcl.DBCGrids, cxLabel;

type
  TMovesForm = class(TForm)
    HitFree: TLabel;
    PanelBottom: TPanel;
  end;

var
  MovesForm: TMovesForm;

implementation

{$R *.dfm}

end.
