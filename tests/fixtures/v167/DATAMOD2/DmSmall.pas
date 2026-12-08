unit DmSmall;

{ DATAMOD-2 fixture: the data module the four D2 rules look at. Lines that must report carry "// FIRE <rule>". }

interface

uses
  System.SysUtils, System.Classes, Data.DB, FireDAC.Comp.Client,
  Vcl.Dialogs; // FIRE datamodule-ui-unit-in-uses

type
  TdmSmall = class(TDataModule)
    conn: TFDConnection;
    qryUsed: TFDQuery;
    updUsed: TFDUpdateSQL;
    qryUnused: TFDQuery; // FIRE datamodule-component-unused
    qryByString: TFDQuery;
    qryWith: TFDQuery;
    dsUnused: TDataSource; // FIRE datamodule-component-unused
    qryShared: TFDQuery; // FIRE dataset-shared-by-unrelated-forms
    qryPair: TFDQuery;
    qryChain: TFDQuery;
    qryCode: TFDQuery; // FIRE dataset-shared-by-unrelated-forms
  public
    procedure Reload;
  end;

var
  dmSmall: TdmSmall;

implementation

{$R *.dfm}

procedure TdmSmall.Reload;
begin
  qryUsed.Open;
  TFDQuery(FindComponent('qryByString')).Open;
  ShowMessage('reloaded');
end;

end.
