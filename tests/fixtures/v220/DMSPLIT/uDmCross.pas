unit uDmCross;

{ D04 fixture: two datasets with different consumers and one routine that names both (cross-part-code). }

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TDmCross = class(TDataModule)
    conX: TFDConnection;
    qryX: TFDQuery;
    qryY: TFDQuery;
  public
    procedure RefreshBoth;
  end;

var
  DmCross: TDmCross;

implementation

{$R *.dfm}

procedure TDmCross.RefreshBoth;
begin
  qryX.Refresh;
  qryY.Refresh;
end;

end.
