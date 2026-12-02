unit dmC;

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TdmC = class(TDataModule)
    qryTwins: TFDQuery;
  end;

var
  dmC: TdmC;

implementation

{$R *.dfm}

end.
