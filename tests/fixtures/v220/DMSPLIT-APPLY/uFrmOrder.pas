unit uFrmOrder;

interface

uses
  System.Classes, Vcl.Forms, Vcl.DBGrids, uDmFat;

type
  TFrmOrder = class(TForm)
    grdOrder: TDBGrid;
    procedure FormShow(Sender: TObject);
  end;

var
  FrmOrder: TFrmOrder;

implementation

{$R *.dfm}

procedure TFrmOrder.FormShow(Sender: TObject);
begin
  DmFat.qryOrderItems.Refresh;
end;

end.