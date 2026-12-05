unit DmOther;

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TdmOther = class(TDataModule)
    qryLink: TFDQuery;
  end;

var
  dmOther: TdmOther;

implementation

{$R *.dfm}

end.
