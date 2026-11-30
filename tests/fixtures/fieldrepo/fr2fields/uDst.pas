unit uDst;

interface

uses
  System.Classes, Vcl.Forms, Data.DB, FireDAC.Comp.Client;

type
  TfrmDst = class(TForm)
    qryItems: TFDQuery;
    qryItemsID: TIntegerField;
    qryItemsUNITID: TIntegerField;
    qryItemsQTY: TIntegerField;
    qryUnits: TFDQuery;
    qryUnitsID: TIntegerField;
    qryUnitsNAME: TStringField;
    qryUnits2: TFDQuery;
    qryUnits2ID: TIntegerField;
    qryUnits2NAME: TStringField;
  end;

implementation

{$R *.dfm}

end.