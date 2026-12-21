unit uFrmBin;

interface

uses
  System.Classes, Vcl.Forms, Data.DB, uDmFat;

type
  TFrmBin = class(TForm)
    dsBin: TDataSource;
    procedure FormShow(Sender: TObject);
  end;

var
  FrmBin: TFrmBin;

implementation

{$R *.dfm}

procedure TFrmBin.FormShow(Sender: TObject);
begin
  DmFat.qryCountry.Open;
end;

end.