unit uFrmReport;

interface

uses
  System.Classes, Vcl.Forms, Data.DB, uDmFat;

type
  TFrmReport = class(TForm)
    dsRep: TDataSource;
    procedure FormShow(Sender: TObject);
  end;

var
  FrmReport: TFrmReport;

implementation

{$R *.dfm}

procedure TFrmReport.FormShow(Sender: TObject);
begin
  uDmFat.DmFat.qryOrderItems.Open;
end;

end.