unit CalcOrder;

interface

uses
  System.Classes, Vcl.Forms, Data.DB, FireDAC.Comp.Client;

type
  TCalcOrderFrm = class(TForm)
    Qry: TFDMemTable;
    QryQTY: TIntegerField;
    QryPRICE: TFloatField;
    QryNAME: TStringField;
    QryTotal: TFloatField;
    QryTax: TFloatField;
    QryLabel: TStringField;
    QryNever: TStringField;
    QryLook: TStringField;
    procedure QryCalcFields(DataSet: TDataSet);
    procedure QryAfterPost(DataSet: TDataSet);
  end;

var
  CalcOrderFrm: TCalcOrderFrm;

implementation

{$R *.dfm}

procedure TCalcOrderFrm.QryCalcFields(DataSet: TDataSet);
begin
  QryTax.AsFloat := QryTotal.AsFloat * 0.2;  // FIRE calc-field-read-before-calculated
  if Qry.FieldByName('TOTAL').IsNull then  // FIRE calc-field-read-before-calculated
    QryLabel.AsString := QryNAME.AsString + ' ' + QryLook.AsString;
  { QryTotal.AsFloat in a comment is no read }
  QryTotal.AsFloat := QryQTY.AsInteger * QryPRICE.AsFloat;
  QryLabel.AsString := QryLabel.AsString + FloatToStr(QryTotal.AsFloat) + QryTax.AsString;
  if QryNever.IsNull then
    Exit;
end;

procedure TCalcOrderFrm.QryAfterPost(DataSet: TDataSet);
begin
  QryTax.AsFloat := QryTotal.AsFloat;
end;

end.
