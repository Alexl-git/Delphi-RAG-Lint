unit uOrders;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.DBCtrls, Data.DB, FireDAC.Comp.Client, FireDAC.Comp.DataSet;

type
  TfrmOrders = class(TForm)
    edtStreet: TDBEdit;
    edtNote: TDBEdit;
    cnnBook: TFDConnection;
    qryOrders: TFDQuery;
    dsOrders: TDataSource;
    tblNotes: TFDTable;
    dsNotes: TDataSource;
    procedure FormCreate(Sender: TObject);
    procedure qryOrdersAfterPost(DataSet: TDataSet);
  end;

var
  frmOrders: TfrmOrders;

implementation

{$R *.dfm}

procedure TfrmOrders.FormCreate(Sender: TObject);
begin
  qryOrders.Open;
  tblNotes.Open;
end;

procedure TfrmOrders.qryOrdersAfterPost(DataSet: TDataSet);
begin
  cnnBook.StartTransaction;
  try
    qryOrders.ApplyUpdates;
    cnnBook.Commit;
    qryOrders.CommitUpdates;
  except
    cnnBook.Rollback;
    raise;
  end;
end;

end.
