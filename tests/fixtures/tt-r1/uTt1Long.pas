unit uTt1Long;

interface

uses
  System.Classes, Vcl.Forms, Data.DB, FireDAC.Comp.Client;

type
  TfrmTt1AVeryLongFormNameForTheHomeLengthTest = class(TForm)
    memAnotherQuiteLongDatasetName: TFDMemTable;
    memAnotherQuiteLongDatasetNameCODE: TStringField;
  end;

implementation

{$R *.dfm}

end.
