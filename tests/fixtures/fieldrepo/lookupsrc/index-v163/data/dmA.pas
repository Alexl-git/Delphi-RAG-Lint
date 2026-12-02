unit dmA;

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TdmA = class(TDataModule)
    qryUnits: TFDQuery;
    qryUnitW: TFDQuery;
    qryCust: TFDQuery;
    qryCustF: TFDQuery;
    qryCustW: TFDQuery;
    qryOpenArg: TFDQuery;
    qryOpenNone: TFDQuery;
    qryItems: TFDQuery;
    qryTwins: TFDQuery;
  end;

var
  dmA: TdmA;

implementation

{$R *.dfm}

end.
