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

  /// <summary>Another user edits the row, or your lock on it is lost; the message says which.</summary>
  ERowLocked = class(ERowServer);

  /// <summary>Loads, locks and saves rows through the server.</summary>
  /// <remarks>Not thread-safe. The calls wait for the answer.</remarks>
  TRowClient = class
  strict private
    FHttp: THTTPClient;
    FUser: string;
    function Send(const pTable, pAction: string; const pRow: IMicObject; var pLock: string): Boolean;
    procedure Change(const pTable, pAction: string; const pRow: IMicObject; const pLock: string);
  public
    /// <summary>Creates a client of the server on SERVER_ADDRESS; nothing is sent yet.</summary>
    /// <param name="pUser">The name other users read when they want a row this client edits.</param>
    constructor Create(const pUser: string);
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
    /// <param name="pLock">The lock of Edit, which stays; '' saves a row that was not opened for editing.</param>
    /// <exception cref="ERowServer">The server refused; nothing was saved.</exception>
    /// <exception cref="ERowLocked">Another user edits the row, or the lock is lost; nothing was saved.</exception>
    procedure Save(const pTable: string; const pRow: IMicObject; const pLock: string = '');
    /// <summary>Reads the row whose key columns pRow has and locks it.</summary>
    /// <param name="pTable">The table of pRow.</param>
    /// <param name="pRow">The row to fill.</param>
    /// <param name="pLock">Gets the lock. It ends 15 minutes after the last Edit, Save or Renew.</param>
    /// <returns>False when no row has this key: a new row needs no lock.</returns>
    /// <exception cref="ERowLocked">Another user edits the row.</exception>
    /// <exception cref="ERowServer">The server refused.</exception>
    function Edit(const pTable: string; const pRow: IMicObject; out pLock: string): Boolean;
    /// <summary>Starts the 15 minutes again; call it while the user works.</summary>
    /// <param name="pTable">The table of pRow.</param>
    /// <param name="pRow">The row.</param>
    /// <param name="pLock">The lock of Edit.</param>
    /// <exception cref="ERowLocked">The lock is lost.</exception>
    procedure Renew(const pTable: string; const pRow: IMicObject; const pLock: string);
    /// <summary>Saves the row and ends the lock.</summary>
    /// <param name="pTable">The table of pRow.</param>
    /// <param name="pRow">The row to save.</param>
    /// <param name="pLock">The lock of Edit.</param>
    /// <exception cref="ERowLocked">The lock is lost; nothing was saved.</exception>
    /// <exception cref="ERowServer">The server refused; nothing was saved.</exception>
    procedure SaveAndExit(const pTable: string; const pRow: IMicObject; const pLock: string);
    /// <summary>Ends the lock without saving: Cancel, or the form closes.</summary>
    /// <param name="pTable">The table of pRow.</param>
    /// <param name="pRow">The row.</param>
    /// <param name="pLock">The lock of Edit.</param>
    /// <exception cref="ERowLocked">The lock was lost before.</exception>
    procedure Release(const pTable: string; const pRow: IMicObject; const pLock: string);
  end;

implementation

uses
  System.Classes,
  System.NetEncoding,
  System.Net.URLClient,
  uMicStreamTypes,
  uOrderDeskProtocol;

constructor TRowClient.Create(const pUser: string);
begin
  inherited Create;
  FUser:= pUser;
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

function TRowClient.Send(const pTable, pAction: string; const pRow: IMicObject; var pLock: string): Boolean;
var
  Request: TMemoryStream;
  Response: IHTTPResponse;
  Headers: TNetHeaders;
begin
  Headers:= [TNetHeader.Create(HEADER_USER, TNetEncoding.URL.Encode(FUser))];
  { a header without a value is an error }
  if pLock <> '' then
    Headers:= Headers + [TNetHeader.Create(HEADER_LOCK, pLock)];
  Request:= TMemoryStream.Create;
  try
    Check(pRow.WriteTo(Request));
    Request.Position:= 0;
    Response:= FHttp.Post(Format('http://%s:%d/%s/%s', [SERVER_ADDRESS, SERVER_PORT, pTable, pAction]), Request, nil,
      Headers);
  finally
    Request.Free;
  end;
  Result:= Response.StatusCode = HTTP_OK;
  if Result then
  begin
    Response.ContentStream.Position:= 0;
    Check(pRow.ReadFrom(Response.ContentStream));
    if pAction = ACTION_EDIT then
      pLock:= Response.HeaderValue[HEADER_LOCK];
  end
  else if Response.StatusCode = HTTP_CONFLICT then
    raise ERowLocked.Create(Response.ContentAsString)
  else if Response.StatusCode <> HTTP_NOT_FOUND then
    raise ERowServer.Create(Response.ContentAsString);
end;

function TRowClient.Load(const pTable: string; const pRow: IMicObject): Boolean;
begin
  var NoLock: string:= '';
  Result:= Send(pTable, ACTION_LOAD, pRow, NoLock);
end;

function TRowClient.Edit(const pTable: string; const pRow: IMicObject; out pLock: string): Boolean;
begin
  pLock:= '';
  Result:= Send(pTable, ACTION_EDIT, pRow, pLock);
end;

procedure TRowClient.Change(const pTable, pAction: string; const pRow: IMicObject; const pLock: string);
begin
  var Lock: string:= pLock;
  if not Send(pTable, pAction, pRow, Lock) then
    raise ERowServer.CreateFmt('%s: %s found no row', [pTable, pAction]);
end;

procedure TRowClient.Save(const pTable: string; const pRow: IMicObject; const pLock: string);
begin
  Change(pTable, ACTION_SAVE, pRow, pLock);
end;

procedure TRowClient.Renew(const pTable: string; const pRow: IMicObject; const pLock: string);
begin
  Change(pTable, ACTION_RENEW, pRow, pLock);
end;

procedure TRowClient.SaveAndExit(const pTable: string; const pRow: IMicObject; const pLock: string);
begin
  Change(pTable, ACTION_SAVE_EXIT, pRow, pLock);
end;

procedure TRowClient.Release(const pTable: string; const pRow: IMicObject; const pLock: string);
begin
  Change(pTable, ACTION_RELEASE, pRow, pLock);
end;

end.
