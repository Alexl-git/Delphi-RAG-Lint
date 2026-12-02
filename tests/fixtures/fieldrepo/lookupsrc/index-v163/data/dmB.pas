unit dmB;

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TdmB = class(TDataModule)
    qryItems: TFDQuery;
  end;

var
  dmB: TdmB;

implementation

{$R *.dfm}

end.
