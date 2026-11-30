unit uFbForm;

{ FIBINV fixture: a data module whose DFM names FIB$FIELDS_INFO in a TableName property. }

interface

uses
  System.Classes, FireDAC.Comp.Client;

type
  TFbForm = class(TDataModule)
    tblFields: TFDTable;
  end;

implementation

{$R *.dfm}

end.