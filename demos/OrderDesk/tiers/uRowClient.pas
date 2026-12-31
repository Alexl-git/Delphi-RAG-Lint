unit uRowClient;

{ The connection between the tiers, client side: sends a row and reads the answer into the same row. }

interface

uses
  System.SysUtils,
  System.Net.HttpClient,
  IuMicObject;

type
  /// <summary>The server refused a request; the message is the text it sent.</summary>
  ERowServer = class(Exception);

  /// <summary>Loads and saves rows through the server.</summary>
  /// <remarks>Not thread-safe. The calls wait for the answer.</remarks>
  TRowClient = class
  strict private
    FHttp: THTTPClient;
    function Send(const pTable, pAction: string; const pRow: IMicObject): Boolean;
  public
    /// <summary>Creates a client of the server on SERVER_ADDRESS; nothing is sent yet.</summary>
    constructor Create;
    /// <summary>Closes the connection.</summary>
    destructor Destroy; override;
    /// <summary>Reads the row whose key columns pRow has.</summary>
    /// <param name="pTable">The table of pRow.</param>
    /// <param name="pRow">The row to fill.</param>
    /// <returns>False when no row has this key; pRow then keeps its values.</returns>
    /// <exception cref="ERowServer">The server refused.</exception>
    function Load(const pTable: string; const pRow: IMicObject): Boolean;
    /// <summary>Inserts the row or updates the one with the same key.</summary>
    /// <param name="pTable">The table of pRow.</param>
    /// <param name="pRow">The row to save.</param>
    /// <exception cref="ERowServer">The server refused; nothing was saved.</exception>
    procedure Save(const pTable: string; const pRow: IMicObject);
  end;

implementation

uses
  System.Classes,
  System.Net.URLClient,
  uMicStreamTypes,
  uOrderDeskProtocol;

constructor TRowClient.Create;
begin
  inherited Create;
  FHttp:= THTTPClient.Create;
  FHttp.ContentType:= MIME_ROW;
end;

destructor TRowClient.Destroy;
begin
  FHttp.Free;
  inherited Destroy;
end;

procedure Check(const pOutcome: TMicStreamResult);
begin
  if not pOutcome.Ok then
    raise ERowServer.Create(pOutcome.Msg);
end;

function TRowClient.Send(const pTable, pAction: string; const pRow: IMicObject): Boolean;
var
  Request: TMemoryStream;
  Response: IHTTPResponse;
begin
  Request:= TMemoryStream.Create;
  try
    Check(pRow.WriteTo(Request));
    Request.Position:= 0;
    Response:= FHttp.Post(Format('http://%s:%d/%s/%s', [SERVER_ADDRESS, SERVER_PORT, pTable, pAction]), Request);
  finally
    Request.Free;
  end;
  Result:= Response.StatusCode = HTTP_OK;
  if Result then
  begin
    Response.ContentStream.Position:= 0;
    Check(pRow.ReadFrom(Response.ContentStream));
  end
  else if Response.StatusCode <> HTTP_NOT_FOUND then
    raise ERowServer.Create(Response.ContentAsString);
end;

function TRowClient.Load(const pTable: string; const pRow: IMicObject): Boolean;
begin
  Result:= Send(pTable, ACTION_LOAD, pRow);
end;

procedure TRowClient.Save(const pTable: string; const pRow: IMicObject);
begin
  if not Send(pTable, ACTION_SAVE, pRow) then
    raise ERowServer.CreateFmt('%s: the row was not saved', [pTable]);
end;

end.
