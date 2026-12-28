unit uParts;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.DBCtrls, Data.DB, FireDAC.Comp.Client, FireDAC.Comp.DataSet, uPipeClient;

type
  TfrmParts = class(TForm)
    edtPart: TDBEdit;
    dsParts: TDataSource;
    procedure FormCreate(Sender: TObject);
  private
    FPipe: TPipeClient;
    FParts: TFDMemTable;
    procedure PartsAfterPost(DataSet: TDataSet);
    procedure LoadParts;
  end;

var
  frmParts: TfrmParts;

implementation

{$R *.dfm}

uses
  System.SysUtils, FireDAC.Stan.Intf, FireDAC.Stan.StorageBin, Pipes.Protocol;

procedure TfrmParts.FormCreate(Sender: TObject);
begin
  FPipe:= TPipeClient.Create;
  FParts:= TFDMemTable.Create(Self);
  FParts.CachedUpdates:= True;
  LoadParts;
  FParts.AfterPost:= PartsAfterPost;
  dsParts.DataSet:= FParts;
end;

procedure TfrmParts.PartsAfterPost(DataSet: TDataSet);
var
  Data, Reply: TMemoryStream;
begin
  Data:= TMemoryStream.Create;
  Reply:= TMemoryStream.Create;
  try
    FParts.SaveToStream(Data, sfBinary);
    if FPipe.ExecuteCommand(cmdDelta, 'TABLE=PARTS', Data, Reply) = rspOK then
      FParts.CommitUpdates;
  finally
    Reply.Free;
    Data.Free;
  end;
end;

procedure TfrmParts.LoadParts;
var
  Reply: TMemoryStream;
begin
  Reply:= TMemoryStream.Create;
  try
    if FPipe.ExecuteCommand(cmdTableLoad, 'TABLE=PARTS', nil, Reply) = rspData then
      FParts.LoadFromStream(Reply, sfBinary);
  finally
    Reply.Free;
  end;
end;

end.
