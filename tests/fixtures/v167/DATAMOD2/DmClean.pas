unit DmClean;

{ DATAMOD-2 fixture: a small data module none of the D2 rules reports (negative). }

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TdmClean = class(TDataModule)
    qryClean: TFDQuery;
    dsClean: TDataSource;
  public
    procedure Load;
  end;

var
  dmClean: TdmClean;

implementation

{$R *.dfm}

procedure TdmClean.Load;
begin
  qryClean.Open;
  dsClean.Enabled:= True;
end;

end.
