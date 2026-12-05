unit CalcForm;

interface

uses
  System.Classes, Vcl.Forms, Data.DB, FireDAC.Comp.Client;

type
  TCalcFrm = class(TForm)
    Qry: TFDMemTable;
    QryNAME: TStringField;
    QryPerRec: TFloatField;
    procedure QryCalcFields(DataSet: TDataSet);
    procedure QryNewRecord(DataSet: TDataSet);
  end;

var
  CalcFrm: TCalcFrm;

implementation

{$R *.dfm}

procedure TCalcFrm.QryCalcFields(DataSet: TDataSet);
begin
  QryNAME.AsString := 'x';  // FIRE oncalcfields-sets-datafield
  Qry.FieldByName('NAME').AsString := 'y';  // FIRE oncalcfields-sets-datafield
  QryPerRec.AsFloat := 1.5;
  Qry.FieldByName('PERREC').AsFloat := 2;
  if QryNAME.AsString = '' then
    Exit;
end;

procedure TCalcFrm.QryNewRecord(DataSet: TDataSet);
begin
  QryNAME.AsString := 'x';
end;

end.
