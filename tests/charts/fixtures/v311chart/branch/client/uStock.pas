unit uStock;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.DBCtrls, Data.DB, FireDAC.Comp.Client, FireDAC.Comp.DataSet, uPipeClient;

type
  TfrmStock = class(TForm)
    edtPlain: TDBEdit;
    edtCached: TDBEdit;
    edtMore: TDBEdit;
    edtNamed: TDBEdit;
    mtPlain: TFDMemTable;
    mtCached: TFDMemTable;
    mtMore: TFDMemTable;
    mtNamed: TFDMemTable;
    dsPlain: TDataSource;
    dsCached: TDataSource;
    dsMore: TDataSource;
    dsNamed: TDataSource;
    procedure FormCreate(Sender: TObject);
  private
    FPipe: TPipeClient;
    procedure LoadPlain(const pTable, pWhere: string; const pTarget: TFDMemTable);
    procedure LoadCached(const pTable: string; const pTarget: TFDMemTable);
    procedure LoadMore(const pTable, pMore: string; const pTarget: TFDMemTable);
    procedure LoadNamed;
  end;

var
  frmStock: TfrmStock;

implementation

{$R *.dfm}

uses
  FireDAC.Stan.Intf, FireDAC.Stan.StorageBin, Pipes.Protocol;

const
  STOCK_TABLE = 'STOCK';

procedure TfrmStock.FormCreate(Sender: TObject);
begin
  FPipe:= TPipeClient.Create;
  LoadPlain('STOCK', 'AMOUNT > 0', mtPlain);
  LoadCached('STOCK', mtCached);
  LoadMore('STOCK', '|FORMAT=FLAT', mtMore);
  LoadNamed;
end;

procedure TfrmStock.LoadPlain(const pTable, pWhere: string; const pTarget: TFDMemTable);
var
  Payload: string;
  Reply  : TMemoryStream;
begin
  Reply:= TMemoryStream.Create;
  try
    Payload:= 'TABLE=' + pTable + '|BLOBS=0|WHERE=' + pWhere;
    if FPipe.ExecuteCommand(cmdTableLoad, Payload, Reply) = rspData then
      pTarget.LoadFromStream(Reply, sfBinary);
  finally
    Reply.Free;
  end;
end;

procedure TfrmStock.LoadCached(const pTable: string; const pTarget: TFDMemTable);
var
  Reply: TMemoryStream;
begin
  Reply:= TMemoryStream.Create;
  try
    if FPipe.ExecuteCommand(cmdTableLoad, 'TABLE=' + pTable + '|SRC=CACHE', Reply) = rspData then
      pTarget.LoadFromStream(Reply, sfBinary);
  finally
    Reply.Free;
  end;
end;

procedure TfrmStock.LoadMore(const pTable, pMore: string; const pTarget: TFDMemTable);
var
  Reply: TMemoryStream;
begin
  Reply:= TMemoryStream.Create;
  try
    if FPipe.ExecuteCommand(cmdTableLoad, 'TABLE=' + pTable + pMore, Reply) = rspData then
      pTarget.LoadFromStream(Reply, sfBinary);
  finally
    Reply.Free;
  end;
end;

procedure TfrmStock.LoadNamed;
var
  Reply: TMemoryStream;
begin
  LoadCached('AUDIT', mtMore);
  Reply:= TMemoryStream.Create;
  try
    if FPipe.ExecuteCommand(cmdTableLoad, 'TABLE=' + STOCK_TABLE + '|BLOBS=0', Reply) = rspData then
      mtNamed.LoadFromStream(Reply, sfBinary);
  finally
    Reply.Free;
  end;
end;

end.