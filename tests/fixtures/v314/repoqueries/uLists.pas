unit uLists;

{ The form of the repository query rules: the test names the components that must report. }

interface

uses
  System.Classes, FireDAC.Comp.Client;

type
  TdmLists = class(TDataModule)
    qryBad: TFDQuery;
    qryGood: TFDQuery;
    qryPart: TFDQuery;
  end;

implementation

{$R *.dfm}

end.