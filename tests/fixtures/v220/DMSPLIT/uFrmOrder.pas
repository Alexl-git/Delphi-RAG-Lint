unit uFrmOrder;

interface

uses
  System.Classes, Vcl.Forms, Vcl.DBGrids, uDmFat, uDmShared, uDmCross, uDmChild, uDmCalls;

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
  DmShared.qryB.Open;
  DmCross.qryY.Open;
  DmChild.qryChild2.Open;
  DmCalls.FindQ(2);
end;

end.
