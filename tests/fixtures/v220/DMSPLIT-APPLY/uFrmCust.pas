unit uFrmCust;

interface

uses
  System.Classes, Vcl.Forms, Vcl.DBGrids, uDmFat;

type
  TFrmCust = class(TForm)
    grdCust: TDBGrid;
    procedure FormShow(Sender: TObject);
  end;

var
  FrmCust: TFrmCust;

implementation

{$R *.dfm}

procedure TFrmCust.FormShow(Sender: TObject);
begin
  DmFat.qryCust.Open;
  DmFat.OpenCustomer;
end;

end.