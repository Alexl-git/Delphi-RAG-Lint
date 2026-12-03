unit uLook;

interface

uses
  System.Classes, Vcl.Forms, Data.DB, FireDAC.Comp.Client;

type
  TfrmLook = class(TForm)
    qryCust: TFDQuery;
    qryStat: TFDQuery;
    qryOrd: TFDQuery;
    qryOrdCUSTNAME: TStringField;
    qryOrdSTATA: TStringField;
    qryOrdSTATB: TStringField;
    qryOrdSTATC: TStringField;
    qryOrdGONE: TStringField;
    qryOrdMULTI: TStringField;
    qryOrdEXC: TStringField;
    qryOrdNOSRC: TStringField;
    qryOrdPLAIN: TStringField;
    qryOrdEMPTYSRC: TStringField;
    qryOrdDMQ: TStringField;
  end;

var
  frmLook: TfrmLook;

implementation

{$R *.dfm}

end.
