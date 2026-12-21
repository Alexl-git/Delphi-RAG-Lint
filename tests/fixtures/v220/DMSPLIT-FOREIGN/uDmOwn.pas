unit uDmOwn;

{ D12B fixture: two datasets with different consumers and one routine PokeOther. }

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TDmOwn = class(TDataModule)
    conF: TFDConnection;
    qryA: TFDQuery;
    qryB: TFDQuery;
  public
    procedure PokeOther;
  end;

var
  DmOwn: TDmOwn;

implementation

uses
  uFrmOther;

{$R *.dfm}

{ qryB through the module's own global: this module's qryB, so the routine names two parts. }
procedure TDmOwn.PokeOther;
begin
  qryA.Refresh;
  DmOwn.qryB.Close;
end;

end.