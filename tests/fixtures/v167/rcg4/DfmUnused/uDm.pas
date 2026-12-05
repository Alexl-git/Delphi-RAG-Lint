unit uDm;

{ G4.4 fixture data module. qryShared is linked only from another form file (DataSet = dmData.qryShared in uDfm.dfm):
  silent. qryLonely is linked from nowhere: it reports. }

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client, FireDAC.Comp.DataSet;

type
  TdmData = class(TDataModule)
    conData: TFDConnection;
    qryShared: TFDQuery;
    qryLonely: TFDQuery; { FIRE }
  end;

var
  dmData: TdmData;

implementation

{$R *.dfm}

end.
