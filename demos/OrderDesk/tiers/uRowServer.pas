unit uRowServer;

{ The connection between the tiers, server side: HTTP requests in, rows out. }

interface

uses
  System.SysUtils,
  IdContext,
  IdCustomHTTPServer,
  IdHTTPServer;

type
  /// <summary>Listens on SERVER_ADDRESS and answers each request with a database connection of its own.</summary>
  /// <remarks>Requests run in threads of the HTTP server, several at a time.</remarks>
  TRowServer = class
  strict private
    FDatabase: string;
    FHttp: TIdHTTPServer;
    procedure Command(pContext: TIdContext; pRequest: TIdHTTPRequestInfo; pResponse: TIdHTTPResponseInfo);
    procedure Answer(const pTable, pAction: string; pRequest: TIdHTTPRequestInfo; pResponse: TIdHTTPResponseInfo);
    procedure Refuse(pResponse: TIdHTTPResponseInfo; pStatus: Integer; const pError: string);
  public
    /// <summary>Creates the server and starts to listen.</summary>
    /// <param name="pDatabase">Full name of the database file.</param>
    /// <remarks>Fails with the error of the HTTP server when the port is in use.</remarks>
    constructor Create(const pDatabase: string);
    /// <summary>Stops the server; running requests end first.</summary>
    destructor Destroy; override;
  end;

implementation

uses
  System.Classes,
  System.NetEncoding,
  IdSocketHandle,
  FireDAC.Comp.Client,
  uOrderDeskProtocol,
  uOrderDeskDb,
  uRowHandler;

constructor TRowServer.Create(const pDatabase: string);
begin
  inherited Create;
  FDatabase:= pDatabase;
  FHttp:= TIdHTTPServer.Create(nil);
  var Binding: TIdSocketHandle:= FHttp.Bindings.Add;
  Binding.IP:= SERVER_ADDRESS;
  Binding.Port:= SERVER_PORT;
  FHttp.OnCommandGet:= Command;
  FHttp.Active:= True;
end;

destructor TRowServer.Destroy;
begin
  FHttp.Free;
  inherited Destroy;
end;

procedure TRowServer.Refuse(pResponse: TIdHTTPResponseInfo; pStatus: Integer; const pError: string);
begin
  pResponse.ResponseNo:= pStatus;
  pResponse.ContentType:= 'text/plain; charset=utf-8';
  pResponse.ContentText:= pError;
end;

procedure TRowServer.Answer(const pTable, pAction: string; pRequest: TIdHTTPRequestInfo; pResponse: TIdHTTPResponseInfo);
var
  Connection: TFDConnection;
  Handler: TRowHandler;
  Reply: TMemoryStream;
  Status: Integer;
begin
  Handler:= nil;
  Reply:= nil;
  Connection:= OpenDatabase(FDatabase);
  try
    Handler:= TRowHandler.Create(Connection);
    Reply:= TMemoryStream.Create;
    Handler.User:= TNetEncoding.URL.Decode(pRequest.RawHeaders.Values[HEADER_USER]);
    Handler.Lock:= pRequest.RawHeaders.Values[HEADER_LOCK];
    pRequest.PostStream.Position:= 0;
    Status:= Handler.Handle(pTable, pAction, pRequest.PostStream, Reply);
    if Status = HTTP_OK then
    begin
      Reply.Position:= 0;
      pResponse.ContentType:= MIME_ROW;
      if pAction = ACTION_EDIT then
        pResponse.CustomHeaders.Values[HEADER_LOCK]:= Handler.Lock;
      { the response frees the stream after sending it }
      pResponse.ContentStream:= Reply;
      Reply:= nil;
    end
    else
      Refuse(pResponse, Status, Handler.Error);
  finally
    Reply.Free;
    Handler.Free;
    Connection.Free;
  end;
end;

procedure TRowServer.Command(pContext: TIdContext; pRequest: TIdHTTPRequestInfo; pResponse: TIdHTTPResponseInfo);
const
  { '/CUSTOMER/load' gives '', 'CUSTOMER' and 'load' }
  PART_TABLE = 1;
  PART_ACTION = 2;
var
  Parts: TArray<string>;
begin
  Parts:= pRequest.Document.Split(['/']);
  if (High(Parts) <> PART_ACTION) or not Assigned(pRequest.PostStream) then
    Refuse(pResponse, HTTP_BAD_REQUEST, 'expected POST /<TABLE>/<action> with a row')
  else
    try
      Answer(Parts[PART_TABLE], Parts[PART_ACTION], pRequest, pResponse);
    except
      { the client gets the text; nothing may leave the thread of the request }
      on E: Exception do
        Refuse(pResponse, HTTP_FAILED, E.Message);
    end;
  Writeln(Format('%s %d', [pRequest.Document, pResponse.ResponseNo]));
end;

end.
