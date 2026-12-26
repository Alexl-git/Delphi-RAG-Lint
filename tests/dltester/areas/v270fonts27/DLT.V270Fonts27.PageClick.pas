unit DLT.V270Fonts27.PageClick;

/// <summary>Clicks rows and links of a page in the WebView2 viewer, for GUI tests.</summary>
/// <remarks>The browser itself performs the click (element.click() as a user gesture): on a test desktop it often counts the page
/// as hidden, and then drops the presses of a mouse. So the way from the link on is tested, not where a link stands on screen.
/// Speaks the DevTools protocol of the browser over a WebSocket on this machine. The viewer must have been started with
/// the environment of PrepareBrowser. The RTL has no WebSocket client, so the few WinHTTP functions are declared here.</remarks>

interface

uses
  Winapi.Windows;

type
  /// <summary>The rows and links of one page.</summary>
  /// <remarks>Synchronous; use it from one thread. Free it before the viewer ends.</remarks>
  TDLPageClick = class
  strict private
    FSession, FConnection, FSocket: Pointer;
    FNextId: Integer;
    function Ask(const pMethod, pParams: string): string;
    procedure Connect(const pPort: Word; const pPath: string);
  public
    /// <summary>Sets the environment that makes a viewer started from now on listen for this class.</summary>
    /// <param name="pFolder">An own browser folder; '' = take the two variables back.</param>
    class procedure PrepareBrowser(const pFolder: string); static;
    /// <summary>Connects to the page on screen.</summary>
    /// <param name="pFolder">The folder given to PrepareBrowser.</param>
    /// <exception cref="EOSError">The browser does not listen (yet).</exception>
    constructor Create(const pFolder: string);
    destructor Destroy; override;
    /// <summary>Clicks the first row, link, button or label whose text starts with pText; one in a closed row is not found.</summary>
    /// <param name="pText">The start of its text.</param>
    /// <returns>False when the page shows no such row or link; nothing was clicked then.</returns>
    function Click(const pText: string): Boolean;
    /// <summary>Asks the page something.</summary>
    /// <param name="pExpression">A JavaScript expression whose value is a text or a number.</param>
    /// <returns>The value as text; '' when it failed.</returns>
    function Read(const pExpression: string): string;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Net.HttpClient,
  System.SysUtils;

const
  WINHTTP = 'winhttp.dll';
  FOLDER_ENV = 'WEBVIEW2_USER_DATA_FOLDER';
  ARGUMENTS_ENV = 'WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS';
  PORT_FILE = 'EBWebView\DevToolsActivePort';
  THIS_MACHINE = '127.0.0.1';
  OPTION_UPGRADE = 114;
  UTF8_MESSAGE = 2;
  UTF8_FRAGMENT = 3;
  BUFFER_SIZE = 65536;
  TIMEOUT_MS = 10000;
  CLICK_SCRIPT = '(()=>{const e=[...document.querySelectorAll("summary,a,button,label")].find(x=>x.checkVisibility()&&x.textContent.trim().startsWith("%s"));' +
    'if(!e)return false;e.click();return true;})()';

function WinHttpOpen(pAgent: PWideChar; pAccess: DWORD; pProxy, pBypass: PWideChar; pFlags: DWORD): Pointer; stdcall; external WINHTTP;
function WinHttpConnect(pSession: Pointer; pServer: PWideChar; pPort: Word; pReserved: DWORD): Pointer; stdcall; external WINHTTP;
function WinHttpOpenRequest(pConnect: Pointer; pVerb, pObject, pVersion, pReferrer: PWideChar; pTypes: Pointer; pFlags: DWORD): Pointer; stdcall; external WINHTTP;
function WinHttpSetOption(pHandle: Pointer; pOption: DWORD; pBuffer: Pointer; pLength: DWORD): BOOL; stdcall; external WINHTTP;
function WinHttpSendRequest(pRequest: Pointer; pHeaders: PWideChar; pHeadersLength: DWORD; pOptional: Pointer; pOptionalLength, pTotal: DWORD;
  pContext: NativeUInt): BOOL; stdcall; external WINHTTP;
function WinHttpReceiveResponse(pRequest, pReserved: Pointer): BOOL; stdcall; external WINHTTP;
function WinHttpWebSocketCompleteUpgrade(pRequest: Pointer; pContext: NativeUInt): Pointer; stdcall; external WINHTTP;
function WinHttpWebSocketSend(pSocket: Pointer; pKind: Integer; pBuffer: Pointer; pLength: DWORD): DWORD; stdcall; external WINHTTP;
function WinHttpWebSocketReceive(pSocket, pBuffer: Pointer; pLength: DWORD; out pRead: DWORD; out pKind: Integer): DWORD; stdcall; external WINHTTP;
function WinHttpCloseHandle(pHandle: Pointer): BOOL; stdcall; external WINHTTP;

class procedure TDLPageClick.PrepareBrowser(const pFolder: string);
begin
  if pFolder = '' then
  begin
    SetEnvironmentVariable(FOLDER_ENV, nil);
    SetEnvironmentVariable(ARGUMENTS_ENV, nil);
  end
  else
  begin
    SetEnvironmentVariable(FOLDER_ENV, PChar(pFolder));
    SetEnvironmentVariable(ARGUMENTS_ENV, '--remote-debugging-port=0'); { 0: the browser picks a free port and writes it down }
  end;
end;

constructor TDLPageClick.Create(const pFolder: string);
begin
  inherited Create;
  var FileName:= TPath.Combine(pFolder, PORT_FILE);
  if not TFile.Exists(FileName) then
    raise EOSError.Create('no browser listens: ' + FileName);
  var Port:= TFile.ReadAllLines(FileName)[0].ToInteger;
  var Client:= THTTPClient.Create;
  try
    Client.ConnectionTimeout:= TIMEOUT_MS;
    Client.ResponseTimeout:= TIMEOUT_MS;
    var Pages:= TJSONObject.ParseJSONValue(Client.Get(Format('http://%s:%d/json/list', [THIS_MACHINE, Port])).ContentAsString) as TJSONArray;
    try
      for var Page in Pages do
        if Page.GetValue<string>('type') = 'page' then
        begin
          var Url:= Page.GetValue<string>('webSocketDebuggerUrl');
          Connect(Port, Url.Substring(Url.IndexOf('/devtools/')));
          Exit;
        end;
    finally
      Pages.Free;
    end;
  finally
    Client.Free;
  end;
  raise EOSError.Create('the browser has no page');
end;

destructor TDLPageClick.Destroy;
begin
  for var Handle in [FSocket, FConnection, FSession] do
    if Handle <> nil then
      WinHttpCloseHandle(Handle);
  inherited;
end;

procedure TDLPageClick.Connect(const pPort: Word; const pPath: string);
begin
  FSession:= WinHttpOpen('dltester', 1 { no proxy }, nil, nil, 0);
  Win32Check(FSession <> nil);
  FConnection:= WinHttpConnect(FSession, THIS_MACHINE, pPort, 0);
  Win32Check(FConnection <> nil);
  var Request:= WinHttpOpenRequest(FConnection, 'GET', PWideChar(pPath), nil, nil, nil, 0);
  Win32Check(Request <> nil);
  try
    Win32Check(WinHttpSetOption(Request, OPTION_UPGRADE, nil, 0));
    Win32Check(WinHttpSendRequest(Request, nil, 0, nil, 0, 0, 0));
    Win32Check(WinHttpReceiveResponse(Request, nil));
    FSocket:= WinHttpWebSocketCompleteUpgrade(Request, 0);
    Win32Check(FSocket <> nil);
  finally
    WinHttpCloseHandle(Request);
  end;
end;

function TDLPageClick.Ask(const pMethod, pParams: string): string;
begin
  Inc(FNextId);
  var Text:= TEncoding.UTF8.GetBytes(Format('{"id":%d,"method":"%s","params":%s}', [FNextId, pMethod, pParams]));
  var Code:= WinHttpWebSocketSend(FSocket, UTF8_MESSAGE, Text, Length(Text));
  if Code <> ERROR_SUCCESS then
    raise EOSError.CreateFmt('%s: send %d', [pMethod, Code]);
  var Answer:= TBytesStream.Create;
  try
    var Buffer: TBytes;
    SetLength(Buffer, BUFFER_SIZE);
    var Kind: Integer;
    repeat
      var Got: DWORD;
      Code:= WinHttpWebSocketReceive(FSocket, Buffer, BUFFER_SIZE, Got, Kind);
      if Code <> ERROR_SUCCESS then
        raise EOSError.CreateFmt('%s: receive %d', [pMethod, Code]);
      Answer.WriteBuffer(Buffer, Got);
    until Kind <> UTF8_FRAGMENT;
    Result:= TEncoding.UTF8.GetString(Answer.Bytes, 0, Answer.Size);
  finally
    Answer.Free;
  end;
end;

function TDLPageClick.Click(const pText: string): Boolean;
begin
  Result:= SameText(Read(Format(CLICK_SCRIPT, [pText])), 'true');
end;

function TDLPageClick.Read(const pExpression: string): string;
begin
  var Script:= TJSONObject.Create;
  var Reply: TJSONValue:= nil;
  try
    Script.AddPair('expression', pExpression);
    Script.AddPair('returnByValue', TJSONBool.Create(True));
    Script.AddPair('userGesture', TJSONBool.Create(True));
    Reply:= TJSONObject.ParseJSONValue(Ask('Runtime.evaluate', Script.ToJSON));
    Result:= if Reply = nil then '' else Reply.GetValue<string>('result.result.value', '');
  finally
    Reply.Free;
    Script.Free;
  end;
end;

end.
