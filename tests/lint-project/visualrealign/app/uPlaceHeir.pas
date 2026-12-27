unit uPlaceHeir;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.DBCtrls, Vcl.DBCGrids, cxLabel, uPlaceBase;

type
  TPlaceHeir = class(TPlaceBase)
    HitHeir: TLabel;
  end;

var
  PlaceHeir: TPlaceHeir;

implementation

{$R *.dfm}

end.
