unit uDmForeign;

{ D12B fixture: two datasets with different consumers and one routine PokeOther. }

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TDmForeign = class(TDataModule)
    conF: TFDConnection;
    qryA: TFDQuery;
    qryB: TFDQuery;
  public
    procedure PokeOther;
  end;

var
  DmForeign: TDmForeign;

implementation

uses
  uFrmOther;

{$R *.dfm}

{ qryB here is the FORM's qryB (FrmOther.qryB), not this module's: it names one part only. }
procedure TDmForeign.PokeOther;
begin
  qryA.Refresh;
  FrmOther.qryB.Close;
end;

end.