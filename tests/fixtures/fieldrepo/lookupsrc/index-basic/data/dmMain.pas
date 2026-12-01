unit dmMain;

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TdmMain = class(TDataModule)
    qryUnits: TFDQuery;
    qryCust: TFDQuery;
    qryCodes: TFDQuery;
  end;

var
  dmMain: TdmMain;

implementation

{$R *.dfm}

end.