unit uDmRoot;

{ D12C fixture: two datasets with different consumers. DmRoot has a descendant (DmSub); DmLone has none. }

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TDmRoot = class(TDataModule)
    conF: TFDConnection;
    qryA: TFDQuery;
    qryB: TFDQuery;
  end;

var
  DmRoot: TDmRoot;

implementation

{$R *.dfm}

end.