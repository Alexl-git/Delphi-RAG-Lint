unit SqlForm;

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TdmSqlForm = class(TDataModule)
    qBad: TFDQuery;
    qGood: TFDQuery;
    uBad: TFDUpdateSQL;
  end;

implementation

{$R *.dfm}

end.
