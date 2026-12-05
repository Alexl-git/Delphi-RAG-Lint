unit FrmCust;

interface

uses
  System.Classes, Vcl.Forms, Vcl.Controls, Vcl.Grids, Vcl.DBGrids, Data.DB;

type
  TfrmCust = class(TForm)
    grdCust: TDBGrid;
    dsForm: TDataSource;
    dsOrd: TDataSource;
    procedure FormShow(Sender: TObject);
  private
    procedure SaveAll;
  end;

var
  frmCust: TfrmCust;

implementation

uses
  DmMain;

{$R *.dfm}

procedure TfrmCust.FormShow(Sender: TObject);
begin
  dmMain.qryCust.Open;
  dmMain.Reload;
end;

procedure TfrmCust.SaveAll;
begin
  dmMain.qryCust.Post;
  dmMain.qryCust.ApplyUpdates(0);
end;

end.
