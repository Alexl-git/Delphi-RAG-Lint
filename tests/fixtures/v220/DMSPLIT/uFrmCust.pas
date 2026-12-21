unit uFrmCust;

interface

uses
  System.Classes, Vcl.Forms, Vcl.DBGrids, uDmFat, uDmShared, uDmCross, uDmChild, uDmCalls;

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
  DmShared.qryA.Open;
  DmCross.qryX.Open;
  DmChild.qryChild.Open;
  DmCalls.FindP(1);
end;

end.
