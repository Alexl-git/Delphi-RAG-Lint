unit uParts;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.DBCtrls, Data.DB, FireDAC.Comp.Client, FireDAC.Comp.DataSet;

type
  TfrmParts = class(TForm)
    edtPart: TDBEdit;
    dsParts: TDataSource;
    procedure FormCreate(Sender: TObject);
  private
    FParts: TFDQuery;
    function SaveParts: Boolean;
    procedure PartsAfterPost(DataSet: TDataSet);
  end;

var
  frmParts: TfrmParts;

implementation

{$R *.dfm}

uses
  uOrders;

procedure TfrmParts.FormCreate(Sender: TObject);
begin
  FParts:= TFDQuery.Create(Self);
  FParts.Connection:= frmOrders.cnnBook;
  FParts.CachedUpdates:= True;
  FParts.SQL.Text:= 'SELECT ID, PART_NAME FROM PARTS';
  FParts.AfterPost:= PartsAfterPost;
  FParts.Open;
  dsParts.DataSet:= FParts;
end;

procedure TfrmParts.PartsAfterPost(DataSet: TDataSet);
begin
  if SaveParts then
    FParts.CommitUpdates;
end;

function TfrmParts.SaveParts: Boolean;
begin
  Result:= FParts.ApplyUpdates = 0;
end;

end.
