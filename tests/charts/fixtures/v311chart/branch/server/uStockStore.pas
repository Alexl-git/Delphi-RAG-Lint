unit uStockStore;

interface

uses
  System.Classes, FireDAC.Comp.Client, Pipes.Protocol;

type
  TAuditMode = (amNone, amAll);

  TStockStore = class
  private
    FConnection: TFDConnection;
    FMode: TAuditMode;
    FVerbose: Boolean;
    procedure WriteAudit(const pNote: string);
    procedure WriteFlat;
    procedure WriteMode;
  public
    constructor Create;
    destructor Destroy; override;
    function HandleTableLoad(const pPayload: string; const pReply: TStream): TResponseID;
  end;

implementation

uses
  FireDAC.Stan.Intf, FireDAC.Stan.Param, FireDAC.Phys.FB, FireDAC.Stan.Def, FireDAC.Stan.Async, FireDAC.DApt, FireDAC.Stan.StorageBin, uStockCache;

constructor TStockStore.Create;
begin
  FConnection:= TFDConnection.Create(nil);
  FConnection.ConnectionDefName:= 'Stock';
end;

destructor TStockStore.Destroy;
begin
  FConnection.Free;
  inherited;
end;

procedure TStockStore.WriteAudit(const pNote: string);
begin
  FConnection.StartTransaction;
  FConnection.ExecSQL('INSERT INTO AUDIT (NOTE) VALUES (:NOTE)', [pNote]);
  FConnection.Commit;
end;

procedure TStockStore.WriteFlat;
begin
  FConnection.StartTransaction;
  FConnection.ExecSQL('INSERT INTO AUDIT (NOTE) VALUES (''flat'')');
  FConnection.Commit;
end;

procedure TStockStore.WriteMode;
begin
  FConnection.StartTransaction;
  FConnection.ExecSQL('INSERT INTO AUDIT (NOTE) VALUES (''mode'')');
  FConnection.Commit;
end;

function TStockStore.HandleTableLoad(const pPayload: string; const pReply: TStream): TResponseID;
var
  Query: TFDQuery;
begin
  Result:= rspError;
  if AnswerFromCache(pPayload, FConnection, pReply) then
  begin
    Result:= rspData;
    Exit;
  end;
  if FVerbose then
    WriteAudit('load');
  if ReadValue(pPayload, KEY_FORMAT) = 'FLAT' then
    WriteFlat;
  case FMode of
    amAll: WriteMode;
  end;
  Query:= TFDQuery.Create(nil);
  try
    Query.Connection:= FConnection;
    Query.SQL.Text:= 'SELECT ID, TITLE FROM STOCK';
    if ReadValue(pPayload, KEY_BLOBS) <> '1' then
      Query.Open;
    Query.SaveToStream(pReply, sfBinary);
    Result:= rspData;
  finally
    Query.Free;
  end;
end;

end.