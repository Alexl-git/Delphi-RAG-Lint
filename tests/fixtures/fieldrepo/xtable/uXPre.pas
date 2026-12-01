unit uXPre;

interface

uses
  Forms, DB, FireDAC.Comp.Client;

type
  TfrmXPre = class(TForm)
    qryPre: TFDQuery;
    procedure qryPreCalcFields(DataSet: TDataSet);
  end;

implementation

{$R *.dfm}

procedure TfrmXPre.qryPreCalcFields(DataSet: TDataSet);
begin
  qryPreLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLL.AsString := FloatToStr(qryPreRVAL.AsFloat) + IntToStr(qryPreDECIMALS.AsInteger);
end;

end.
