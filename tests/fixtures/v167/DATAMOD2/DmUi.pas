unit DmUi;

{ DATAMOD-2 fixture: a data module that reaches the form FrmA through its global variable. datamodule-form-global
  reports the reach, so datamodule-ui-unit-in-uses stays silent on "uses FrmA" (one finding per place). }

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TdmUi = class(TDataModule)
    qryUi: TFDQuery;
  public
    procedure ShowIt;
  end;

var
  dmUi: TdmUi;

implementation

uses
  FrmA;

{$R *.dfm}

procedure TdmUi.ShowIt;
begin
  qryUi.Open;
  FrmA.Caption:= 'reloaded'; // FIRE datamodule-form-global
end;

end.
