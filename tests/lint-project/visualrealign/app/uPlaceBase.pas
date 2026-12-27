unit uPlaceBase;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.DBCtrls, Vcl.DBCGrids, cxLabel;

type
  TPlaceBase = class(TForm)
    PanelBase: TPanel;
    HitBeside: TLabel;
    HitBase: TLabel;
    EdBase: TEdit;
    EdMore: TEdit;
  end;

var
  PlaceBase: TPlaceBase;

implementation

{$R *.dfm}

end.
