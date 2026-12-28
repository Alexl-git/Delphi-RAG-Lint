unit uOrders;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.DBCtrls, Data.DB, FireDAC.Comp.Client, FireDAC.Comp.DataSet, uPipeClient;

type
  TfrmOrders = class(TForm)
    edtStreet: TDBEdit;
    mtOrders: TFDMemTable;
    dsOrders: TDataSource;
    procedure FormCreate(Sender: TObject);
    procedure mtOrdersAfterPost(DataSet: TDataSet);
  private
    FPipe: TPipeClient;
    procedure LoadTable(const pTable: string; const pTarget: TFDMemTable);
  end;

var
  frmOrders: TfrmOrders;

implementation

{$R *.dfm}

uses
  System.SysUtils, FireDAC.Stan.Intf, FireDAC.Stan.StorageBin, Pipes.Protocol;

procedure TfrmOrders.FormCreate(Sender: TObject);
begin
  FPipe:= TPipeClient.Create;
  LoadTable('ORDERS', mtOrders);
end;

procedure TfrmOrders.mtOrdersAfterPost(DataSet: TDataSet);
var
  Data, Reply: TMemoryStream;
begin
  if mtOrders.ChangeCount = 0 then
    Exit;
  Data:= TMemoryStream.Create;
  Reply:= TMemoryStream.Create;
  try
    mtOrders.SaveToStream(Data, sfBinary);
    if FPipe.ExecuteCommand(cmdDelta, 'TABLE=ORDERS', Data, Reply) = rspOK then
      mtOrders.CommitUpdates
    else
      mtOrders.CancelUpdates;
  finally
    Reply.Free;
    Data.Free;
  end;
end;

procedure TfrmOrders.LoadTable(const pTable: string; const pTarget: TFDMemTable);
var
  Reply: TMemoryStream;
begin
  Reply:= TMemoryStream.Create;
  try
    if FPipe.ExecuteCommand(cmdTableLoad, 'TABLE=' + pTable, nil, Reply) <> rspData then
      raise Exception.Create('The server did not send the table ' + pTable);
    pTarget.LoadFromStream(Reply, sfBinary);
  finally
    Reply.Free;
  end;
end;

end.
