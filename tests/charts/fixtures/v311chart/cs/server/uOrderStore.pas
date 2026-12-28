unit uOrderStore;

interface

uses
  System.Classes, FireDAC.Comp.Client, FireDAC.Stan.Intf, FireDAC.DatS, FireDAC.Stan.Option, FireDAC.Stan.Param, Data.DB, Pipes.Protocol;

type
  TOrderStore = class
  private
    FConnection: TFDConnection;
    procedure UpdateRecord(ASender: TDataSet; ARequest: TFDUpdateRequest; var AAction: TFDErrorAction; AOptions: TFDUpdateRowOptions);
  public
    constructor Create;
    destructor Destroy; override;
    function HandleTableLoad(const pReply: TStream): TResponseID;
    function HandleDelta(const pData: TStream): TResponseID;
  end;

implementation

uses
  FireDAC.Phys.FB, FireDAC.Stan.Def, FireDAC.Stan.Async, FireDAC.DApt, FireDAC.Stan.StorageBin;

constructor TOrderStore.Create;
begin
  FConnection:= TFDConnection.Create(nil);
  FConnection.ConnectionDefName:= 'OrderBook';
end;

destructor TOrderStore.Destroy;
begin
  FConnection.Free;
  inherited;
end;

function TOrderStore.HandleTableLoad(const pReply: TStream): TResponseID;
var
  Query: TFDQuery;
begin
  Query:= TFDQuery.Create(nil);
  try
    Query.Connection:= FConnection;
    Query.SQL.Text:= 'SELECT ID, STREET FROM ORDERS';
    Query.Open;
    Query.SaveToStream(pReply, sfBinary);
    Result:= rspData;
  finally
    Query.Free;
  end;
end;

function TOrderStore.HandleDelta(const pData: TStream): TResponseID;
var
  Changes: TFDMemTable;
  Errors : Integer;
begin
  Changes:= TFDMemTable.Create(nil);
  try
    Changes.LoadFromStream(pData, sfBinary);
    Changes.OnUpdateRecord:= UpdateRecord;
    FConnection.StartTransaction;
    Errors:= Changes.ApplyUpdates;
    if Errors = 0 then
    begin
      FConnection.Commit;
      Result:= rspOK;
    end
    else
    begin
      FConnection.Rollback;
      Result:= rspError;
    end;
  finally
    Changes.Free;
  end;
end;

procedure TOrderStore.UpdateRecord(ASender: TDataSet; ARequest: TFDUpdateRequest; var AAction: TFDErrorAction; AOptions: TFDUpdateRowOptions);
var
  Command: TFDQuery;
begin
  Command:= TFDQuery.Create(nil);
  try
    Command.Connection:= FConnection;
    Command.SQL.Text:= 'UPDATE ORDERS SET STREET = :STREET WHERE ID = :ID';
    Command.ParamByName('STREET').AsString:= ASender.FieldByName('STREET').AsString;
    Command.ParamByName('ID').AsInteger:= ASender.FieldByName('ID').AsInteger;
    Command.ExecSQL;
    AAction:= eaApplied;
  finally
    Command.Free;
  end;
end;

end.
