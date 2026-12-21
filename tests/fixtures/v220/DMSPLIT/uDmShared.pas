unit uDmShared;

{ D04 fixture: two datasets with different consumers whose AfterOpen events name ONE handler (shared-handler). }

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TDmShared = class(TDataModule)
    conS: TFDConnection;
    qryA: TFDQuery;
    qryB: TFDQuery;
    procedure SharedAfterOpen(DataSet: TDataSet);
  end;

var
  DmShared: TDmShared;

implementation

{$R *.dfm}

procedure TDmShared.SharedAfterOpen(DataSet: TDataSet);
begin
  DataSet.First;
end;

end.
