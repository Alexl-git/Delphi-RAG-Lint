# Rule examples: security

All groups: [Rule examples](Rule-Examples).

## alloc-size-from-data

Memory is sized (SetLength, GetMem, AllocMem, ReallocMem, Stream.Size) by a number read from a stream, reader or handle in the same routine, with no comparison with an upper limit in between: damaged or hostile data can ask for gigabytes (CWE-789)

The number comes from the file. A damaged or hostile file can say two billion, and the program asks for that much memory before it reads a single byte of the data.

Default: ON, warning. The code uses `System.Classes`.

**Wrong**

```pascal
function ReadBlock(ASource: TStream): TArray<Byte>;
var
  Size: Integer;
begin
  ASource.ReadBuffer(Size, SizeOf(Size));
  SetLength(Result, Size);
  ASource.ReadBuffer(Result, Size);
end;
```

**Right**

```pascal
const
  MaxBlockSize = 1_000_000;

function ReadBlock(ASource: TStream): TArray<Byte>;
var
  Size: Integer;
begin
  ASource.ReadBuffer(Size, SizeOf(Size));
  if (Size < 0) or (Size > MaxBlockSize) then
    raise EReadError.CreateFmt('Damaged file: a block of %d bytes', [Size]);
  SetLength(Result, Size);
  ASource.ReadBuffer(Result, Size);
end;
```

## bidi-control

Bidirectional control character in the source: the code can read differently from how it compiles

The character U+202E turns the direction of the text around. The editor then shows a comment where the compiler sees code, or the other way round, and a reviewer approves something he cannot see. It is written as [U+202E] here.

Default: ON, warning.

**Wrong**

```pascal
procedure DeleteAccount(AIsAdmin: Boolean);
begin
  {[U+202E] } if AIsAdmin then {[U+202E] only for admins }
    Writeln('deleted');
end;
```

**Right**

```pascal
procedure DeleteAccount(AIsAdmin: Boolean);
begin
  // only for admins
  if AIsAdmin then
    Writeln('deleted');
end;
```

## cleartext-credential-storage

Secret stored in clear text (CWE-312, CWE-256) -- WriteString of a password/secret/token key; encrypt it (DPAPI) or keep it in a secret store.

Everybody who can read the file, or a backup of it, has the password. Keep the user name and ask for the password, or let Windows encrypt it (CryptProtectData).

Default: ON, warning. The code uses `System.IniFiles`.

**Wrong**

```pascal
procedure SaveLogin(ASettings: TIniFile; const AUser, APassword: string);
begin
  ASettings.WriteString('Login', 'User', AUser);
  ASettings.WriteString('Login', 'Password', APassword);
end;
```

**Right**

```pascal
// The password is not stored: the login window asks for it.
procedure SaveLogin(ASettings: TIniFile; const AUser: string);
begin
  ASettings.WriteString('Login', 'User', AUser);
end;
```

## cleartext-protocol

Clear-text protocol (CWE-319) -- FTP and Telnet send credentials and data unencrypted; use SFTP / FTPS (TIdFTP with UseTLS) or SSH.

FTP sends the name, the password and the file readable for everybody on the way. HTTPS (or SFTP) encrypts all of it.

Default: ON, warning. The code uses `System.Net.HttpClient, IdFTP`.

**Wrong**

```pascal
procedure Upload(const AHost, AFileName: string);
var
  Ftp: TIdFTP;
begin
  Ftp := TIdFTP.Create(nil);
  try
    Ftp.Host := AHost;
    Ftp.Connect;
    Ftp.Put(AFileName);
  finally
    Ftp.Free;
  end;
end;
```

**Right**

```pascal
procedure Upload(const AHost, AFileName: string);
const
  TimeoutMs = 30_000;
var
  Client: THTTPClient;
begin
  Client := THTTPClient.Create;
  try
    Client.ConnectionTimeout := TimeoutMs;
    Client.Put('https://' + AHost + '/upload', AFileName);
  finally
    Client.Free;
  end;
end;
```

## cleartext-transport

Cleartext transport (CWE-319) -- an http:// URL or TLS switched off; use https:// / UseTLS = utUseRequireTLS.

Everybody between the program and the server can read the answer and change it. One letter in the address switches the encryption on.

Default: ON, warning. The code uses `System.Net.HttpClient`.

**Wrong**

```pascal
function LoadPrices(AClient: THTTPClient): string;
begin
  Result := AClient.Get('http://prices.example.com/today').ContentAsString;
end;
```

**Right**

```pascal
function LoadPrices(AClient: THTTPClient): string;
begin
  Result := AClient.Get('https://prices.example.com/today').ContentAsString;
end;
```

## cookie-not-httponly

Cookie readable from script (CWE-1004) -- HttpOnly := False lets any script on the page, and so any XSS flaw, read the session cookie; set HttpOnly := True.

Any script in the page can read the cookie. One foreign script is enough, and somebody else has the session of your user.

Default: ON, warning. The code uses `Web.HTTPApp`.

**Wrong**

```pascal
procedure SendSession(AResponse: TWebResponse; const AId: string);
var
  Cookie: TCookie;
begin
  Cookie := AResponse.Cookies.Add;
  Cookie.Name := 'session';
  Cookie.Value := AId;
  Cookie.Secure := True;
  Cookie.HttpOnly := False;
end;
```

**Right**

```pascal
procedure SendSession(AResponse: TWebResponse; const AId: string);
var
  Cookie: TCookie;
begin
  Cookie := AResponse.Cookies.Add;
  Cookie.Name := 'session';
  Cookie.Value := AId;
  Cookie.Secure := True;
  Cookie.HttpOnly := True;
end;
```

## cookie-not-secure

Cookie sent without the Secure flag (CWE-614) -- it also travels over plain HTTP, where a network observer reads the session id; set Secure := True.

The browser also sends this cookie over plain HTTP. Whoever listens in the same wireless network has the session.

Default: ON, warning. The code uses `Web.HTTPApp`.

**Wrong**

```pascal
procedure SendSession(AResponse: TWebResponse; const AId: string);
var
  Cookie: TCookie;
begin
  Cookie := AResponse.Cookies.Add;
  Cookie.Name := 'session';
  Cookie.Value := AId;
  Cookie.HttpOnly := True;
  Cookie.Secure := False;
end;
```

**Right**

```pascal
procedure SendSession(AResponse: TWebResponse; const AId: string);
var
  Cookie: TCookie;
begin
  Cookie := AResponse.Cookies.Add;
  Cookie.Name := 'session';
  Cookie.Value := AId;
  Cookie.HttpOnly := True;
  Cookie.Secure := True;
end;
```

## cookie-without-secure

A routine that adds a response cookie (Cookies.Add, TIdCookie.Create, AddServerCookie) and never mentions Secure or HttpOnly: the missing flag(s) are named (CWE-614 / CWE-1004)

Both protections are off until you switch them on. Without them the cookie travels over plain HTTP, and every script in the page can read it.

Default: ON, warning. The code uses `Web.HTTPApp`.

**Wrong**

```pascal
procedure SendSession(AResponse: TWebResponse; const AId: string);
var
  Cookie: TCookie;
begin
  Cookie := AResponse.Cookies.Add;
  Cookie.Name := 'session';
  Cookie.Value := AId;
end;
```

**Right**

```pascal
procedure SendSession(AResponse: TWebResponse; const AId: string);
var
  Cookie: TCookie;
begin
  Cookie := AResponse.Cookies.Add;
  Cookie.Name := 'session';
  Cookie.Value := AId;
  Cookie.Secure := True;
  Cookie.HttpOnly := True;
end;
```

## cors-allow-any-origin

CORS open to every origin (CWE-942) -- Access-Control-Allow-Origin: \* lets any web site read this response through the visitor's browser; name the allowed origins.

The star lets every web site in the world read this answer in the browser of your user. Name the site that may.

Default: ON, warning. The code uses `Web.HTTPApp`.

**Wrong**

```pascal
procedure AllowShop(AResponse: TWebResponse);
begin
  AResponse.SetCustomHeader('Access-Control-Allow-Origin', '*');
end;
```

**Right**

```pascal
procedure AllowShop(AResponse: TWebResponse);
begin
  AResponse.SetCustomHeader('Access-Control-Allow-Origin', 'https://shop.example.com');
end;
```

## credential-compared-to-literal

Hard-coded credential check (CWE-798) -- a password / secret / PIN / token value is compared to a string literal; the secret ships in the binary. Compare a salted hash loaded from configuration or a secret store.

The password is in the exe for everybody who opens it with a viewer, and it is the same for all customers. Compare a hash that comes from outside.

Default: OFF, warning. The code uses `System.SysUtils, System.Hash`.

**Wrong**

```pascal
function MayEnter(const APassword: string): Boolean;
begin
  Result := APassword = 'Winter2025';
end;
```

**Right**

```pascal
function MayEnter(const APassword, ASalt, AStoredHash: string): Boolean;
begin
  Result := SameText(THashSHA2.GetHashString(ASalt + APassword), AStoredHash);
end;
```

**Delphi 5**

System.Hash came with Delphi XE8. Older versions need a library for SHA-256.

## credential-exposure

A credential value reaches a log call, the text of an exception or a file -- a text parameter, field, property, local, edit control or stored key named like a password, API key or access token flows there, across routines (CWE-532 log, CWE-209 error message, CWE-312 file). Reported where the credential is passed on; a value that went through a routine named encrypt / hash / mask is not reported

Log files are copied, mailed and kept for years. A password in them is known to everybody who ever looked for an error.

Default: ON, warning.

**Wrong**

```pascal
procedure LogLine(const AText: string);
begin
  Writeln(ErrOutput, AText);
end;

procedure Login(const AUser, APassword: string);
begin
  LogLine('Login of ' + AUser + ' with ' + APassword);
end;
```

**Right**

```pascal
procedure LogLine(const AText: string);
begin
  Writeln(ErrOutput, AText);
end;

procedure Login(const AUser, APassword: string);
begin
  LogLine('Login of ' + AUser);
  if APassword = '' then
    LogLine('The password is empty');
end;
```

## credential-in-url-or-header

Credential written in the source (CWE-798) -- a URL that carries user:password@ or a literal Authorization header value; read it from configuration or a secret store and add it at run time.

Everybody who has the program has the password: any viewer shows the texts in an exe. And a new password needs a new version.

Default: ON, warning. The code uses `System.SysUtils, System.Net.HttpClient`.

**Wrong**

```pascal
function LoadReport(AClient: THTTPClient): string;
begin
  Result := AClient.Get('https://reader:Winter2025@reports.intranet/today').ContentAsString;
end;
```

**Right**

```pascal
function LoadReport(AClient: THTTPClient): string;
begin
  AClient.CustomHeaders['Authorization'] := 'Bearer ' + GetEnvironmentVariable('REPORT_TOKEN');
  Result := AClient.Get('https://reports.intranet/today').ContentAsString;
end;
```

## crypto-key-too-short

Key too short (CWE-326) -- DSA / DH below 2048 bits, an elliptic curve below 224 bits or a symmetric key below 128 bits can be broken; use DSA / DH 2048+, P-256 or better, AES-128+.

A key of 512 bits is broken in hours on rented computers. 2048 bits cost you a moment once, when the parameters are made.

Default: ON, warning.

**Wrong**

```pascal
function DH_generate_parameters_ex(ADh: Pointer; ABits, AGenerator: Integer; ACallback: Pointer): Integer; cdecl; external 'libcrypto-3-x64.dll';

function NewKeyExchange(ADh: Pointer): Boolean;
begin
  Result := DH_generate_parameters_ex(ADh, 512, 2, nil) = 1;
end;
```

**Right**

```pascal
function DH_generate_parameters_ex(ADh: Pointer; ABits, AGenerator: Integer; ACallback: Pointer): Integer; cdecl; external 'libcrypto-3-x64.dll';

function NewKeyExchange(ADh: Pointer): Boolean;
begin
  Result := DH_generate_parameters_ex(ADh, 2048, 2, nil) = 1;
end;
```

## db-transport-not-secured

Database connection without transport protection (CWE-319, CWE-295) -- encryption is switched off or any server certificate is accepted, so the login and the data can be read or changed on the network; require encryption and validate the server certificate.

The login and all data travel readable through the network. With Encrypt=Yes, and a certificate that is checked, nobody on the way can read or change them.

Default: OFF, warning. The code uses `FireDAC.Comp.Client`.

**Wrong**

```pascal
procedure Prepare(AConnection: TFDConnection);
begin
  AConnection.Params.Add('DriverID=MSSQL');
  AConnection.Params.Add('Encrypt=No');
end;
```

**Right**

```pascal
procedure Prepare(AConnection: TFDConnection);
begin
  AConnection.Params.Add('DriverID=MSSQL');
  AConnection.Params.Add('Encrypt=Yes');
end;
```

## decompress-without-limit

Compressed data is expanded whole (ZDecompress, ZDecompressStream, CopyFrom / LoadFromStream of a decompression stream) with no limit on the output size (CWE-409). Turn it on where compressed data can come from outside

A few kilobytes of compressed zeros become gigabytes, and the server has no memory left. Read in blocks and stop at a limit.

Default: OFF, warning. The code uses `System.SysUtils, System.Classes, System.ZLib`.

**Wrong**

```pascal
procedure Expand(ASource, ATarget: TStream);
var
  Reader: TZDecompressionStream;
begin
  Reader := TZDecompressionStream.Create(ASource);
  try
    ATarget.CopyFrom(Reader, 0);
  finally
    Reader.Free;
  end;
end;
```

**Right**

```pascal
procedure Expand(ASource, ATarget: TStream);
const
  MaxSize = 50_000_000;
var
  Reader: TZDecompressionStream;
  Block: TBytes;
  Count: Integer;
begin
  SetLength(Block, $FFFF);
  Reader := TZDecompressionStream.Create(ASource);
  try
    repeat
      Count := Reader.Read(Block, Length(Block));
      if ATarget.Size + Count > MaxSize then
        raise EReadError.Create('The data is too large');
      ATarget.WriteBuffer(Block, Count);
    until Count = 0;
  finally
    Reader.Free;
  end;
end;
```

## dfm-hardcoded-credential

A credential-named DFM property (Password/Secret/ApiKey) holds a literal string

The form is part of the exe, and any resource viewer shows it. The password of the database is public with the first download. Ask for it, or read it from a protected place, when the program starts.

Default: ON, warning.

**Wrong**

```dfm
object OrderModule: TOrderModule
  object Connection: TFDConnection
    UserName = 'shop'
    Password = 'Winter2025'
  end
end
```

**Right**

```dfm
object OrderModule: TOrderModule
  object Connection: TFDConnection
    UserName = 'shop'
    LoginPrompt = True
  end
end
```

## dfm-password-edit-unmasked

Edit control named like a password field has no PasswordChar -- the secret is shown on screen

Everybody who looks at the screen reads the password with the user, in the office and in every video meeting.

Default: ON, info.

**Wrong**

```pascal
unit LoginForms;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TLoginForm = class(TForm)
    PasswordEdit: TEdit;
  public
    function Password: string;
  end;

implementation

{$R *.dfm}

function TLoginForm.Password: string;
begin
  Result := PasswordEdit.Text;
end;

end.
```

```dfm
object LoginForm: TLoginForm
  object PasswordEdit: TEdit
    TabOrder = 0
  end
end
```

**Right**

```pascal
unit LoginForms;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TLoginForm = class(TForm)
    PasswordEdit: TEdit;
  public
    function Password: string;
  end;

implementation

{$R *.dfm}

function TLoginForm.Password: string;
begin
  Result := PasswordEdit.Text;
end;

end.
```

```dfm
object LoginForm: TLoginForm
  object PasswordEdit: TEdit
    PasswordChar = '*'
    TabOrder = 0
  end
end
```

## empty-db-password

Empty database password (CWE-258) -- the connection logs in with no secret; read the password from configuration or a secret store.

Everybody who reaches the server is in the database, with all rights of this user. Read the password from a protected place.

Default: ON, warning. The code uses `FireDAC.Comp.Client, FireDAC.Stan.Intf`.

**Wrong**

```pascal
procedure Connect(AConnection: TFDConnection);
begin
  AConnection.Params.UserName := 'shop';
  AConnection.Params.Password := '';
  AConnection.Open;
end;
```

**Right**

```pascal
procedure Connect(AConnection: TFDConnection; const APassword: string);
begin
  AConnection.Params.UserName := 'shop';
  AConnection.Params.Password := APassword;
  AConnection.Open;
end;
```

## exception-text-in-response

Exception text sent in a response (CWE-209) -- log E.Message server-side and return a generic error to the client.

The message tells a stranger the names of your tables, files and servers. He needs only to know that it went wrong; the details belong into your log.

Default: ON, info. The code uses `System.SysUtils, Web.HTTPApp`.

**Wrong**

```pascal
procedure Answer(AResponse: TWebResponse; const AWork: TProc);
begin
  try
    AWork;
  except
    on E: Exception do
      AResponse.Content := E.Message;
  end;
end;
```

**Right**

```pascal
procedure Answer(AResponse: TWebResponse; const AWork: TProc);
begin
  try
    AWork;
  except
    on E: Exception do
    begin
      Writeln(ErrOutput, E.Message);
      AResponse.StatusCode := 500;
      AResponse.Content := 'The request failed. Please try again later.';
    end;
  end;
end;
```

## taint-command-injection

Tainted data reaches a process launch sink -- a catalogued source flows across routines into ShellExecute / CreateProcess / WinExec (CWE-78)

The text comes from outside and becomes part of a command line. A caller who writes "x & del *.*" runs two commands. For a list of files no other program is needed.

Default: ON, error. The code uses `Winapi.Windows, Winapi.ShellAPI, System.IOUtils`.

**Wrong**

```pascal
procedure ListFolder(const AFolder: string);
begin
  ShellExecute(0, 'open', 'cmd.exe', PChar('/c dir ' + AFolder), nil, SW_SHOWNORMAL);
end;

procedure ListFromCommandLine;
begin
  ListFolder(ParamStr(1));
end;
```

**Right**

```pascal
procedure ListFolder(const AFolder: string);
begin
  for var FileName: string in TDirectory.GetFiles(AFolder) do
    Writeln(FileName);
end;

procedure ListFromCommandLine;
begin
  ListFolder(ParamStr(1));
end;
```

## taint-deserialization

Tainted data reaches a deserializer sink -- a catalogued source (request body) flows across routines into a component / object reader (CWE-502); a value cleaned by a deser sanitizer stops the path

The text is a form description. Whoever reads the result creates the components that the other side named, with the properties it chose.

Default: ON, error. The code uses `Web.HTTPApp, System.Classes, System.SysUtils`.

**Wrong**

```pascal
procedure ConvertLayout(ARequest: TWebRequest; ALayout: TStream);
begin
  var Text: TStringStream := TStringStream.Create(ARequest.Content);
  try
    ObjectTextToBinary(Text, ALayout);
  finally
    Text.Free;
  end;
end;
```

**Right**

```pascal
function LoadLayout(ARequest: TWebRequest): Integer;
begin
  Result := StrToIntDef(ARequest.ContentFields.Values['width'], 0);
end;
```

## taint-format-string

Tainted data reaches the FORMAT argument of Format / WideFormat / FmtStr / StrFmt / StrLFmt / FormatBuf / TStringBuilder.AppendFormat / Exception.CreateFmt -- a catalogued source flows across routines into a format slot (CWE-134 uncontrolled format string); tainted ARGUMENTS of a literal format are fine; command-line sources are trusted. OFF by default

The caller writes the format text. A "%d" in it raises an exception, because the value is a string.

Default: OFF, warning. The code uses `Web.HTTPApp, System.SysUtils, System.Classes`.

**Wrong**

```pascal
function Greeting(const AName: string; ARequest: TWebRequest): string;
begin
  var Pattern: string := ARequest.QueryFields.Values['text'];
  Result := Format(Pattern, [AName]);
end;
```

**Right**

```pascal
function Greeting(const AName: string; ARequest: TWebRequest): string;
begin
  var Welcome: string := ARequest.QueryFields.Values['text'];
  Result := Format('%s %s', [Welcome, AName]);
end;
```

## taint-html-output

Tainted data reaches an HTML response write -- a catalogued source (request field) flows across routines into a response content member (CWE-79); an encoded value (html sanitizer) stops the path

The text of the request goes back to the browser as it is. A link with a script in it runs that script in the browser of whoever clicks on it.

Default: ON, error. The code uses `Web.HTTPApp, System.NetEncoding, System.Classes, System.SysUtils`.

**Wrong**

```pascal
procedure ShowName(ARequest: TWebRequest; AResponse: TWebResponse);
begin
  var Name: string := ARequest.QueryFields.Values['name'];
  AResponse.Content := '<p>Hello ' + Name + '</p>';
end;
```

**Right**

```pascal
procedure ShowName(ARequest: TWebRequest; AResponse: TWebResponse);
begin
  var Name: string := ARequest.QueryFields.Values['name'];
  AResponse.Content := '<p>Hello ' + TNetEncoding.HTML.Encode(Name) + '</p>';
end;
```

## taint-log

Tainted data reaches a log sink -- a catalogued source flows across routines into a log call (CWE-117 log forging); an encoded value stops the path

A line break in the text makes a second log line, and that line can say anything.

Default: OFF, warning. The code uses `Web.HTTPApp, Winapi.Windows, System.SysUtils, System.Classes`.

**Wrong**

```pascal
procedure LogLogin(ARequest: TWebRequest);
begin
  var Name: string := ARequest.QueryFields.Values['name'];
  OutputDebugString(PChar('login ' + Name));
end;
```

**Right**

```pascal
procedure LogLogin(ARequest: TWebRequest);
begin
  var Name: string := ARequest.QueryFields.Values['name'];
  OutputDebugString(PChar('login ' + Name.Replace(#13, ' ').Replace(#10, ' ')));
end;
```

## taint-mail-header

Text from another machine reaches a mail header -- a request field or a response body flows across routines into TIdMessage.Subject / .Organization / .References / .InReplyTo / .MsgId / .ContentType / .ExtraHeaders / .AddHeader, TIdEMailAddressItem.Address or the subject of TIdSMTP.QuickSend (CWE-93); a line break in it adds headers or recipients. A routine that tests for or removes line breaks stops the path. OFF by default

A line break in the subject ends the header line. The caller then adds lines of his own, for example more recipients.

Default: OFF, warning. The code uses `Web.HTTPApp, IdMessage, System.SysUtils, System.Classes`.

**Wrong**

```pascal
procedure FillMail(AMail: TIdMessage; ARequest: TWebRequest);
begin
  var Title: string := ARequest.ContentFields.Values['title'];
  AMail.Subject := Title;
end;
```

**Right**

```pascal
procedure FillMail(AMail: TIdMessage; ARequest: TWebRequest);
begin
  var Title: string := ARequest.ContentFields.Values['title'];
  AMail.Subject := Title.Replace(#13, ' ').Replace(#10, ' ');
end;
```

## taint-open-redirect

Tainted data reaches a redirect target -- a catalogued source (request field) flows across routines into TWebResponse.SendRedirect / .Location or TIdHTTPResponseInfo.Redirect / .Location (CWE-601 open redirect); every tainted target reports (a relative path cannot be told from an absolute URL). OFF by default

The target of the redirect comes from the request. A link to your site then leads to a copy of it on another site.

Default: OFF, warning. The code uses `Web.HTTPApp, System.SysUtils, System.Classes`.

**Wrong**

```pascal
procedure GoBack(ARequest: TWebRequest; AResponse: TWebResponse);
begin
  var Target: string := ARequest.QueryFields.Values['back'];
  AResponse.SendRedirect(Target);
end;
```

**Right**

```pascal
procedure GoBack(ARequest: TWebRequest; AResponse: TWebResponse);
begin
  if ARequest.QueryFields.Values['back'] = 'orders' then
    AResponse.SendRedirect('/orders')
  else
    AResponse.SendRedirect('/');
end;
```

## taint-path-traversal

Tainted data reaches a file-system path sink -- a catalogued source flows across routines into a file / directory API (CWE-22)

The name comes from the request. With "..\..\" in it the caller reads files outside the folder.

Default: ON, warning. The code uses `Web.HTTPApp, System.SysUtils, System.Classes, System.IOUtils`.

**Wrong**

```pascal
function ReadReport(const AFolder: string; ARequest: TWebRequest): string;
begin
  var Name: string := ARequest.QueryFields.Values['name'];
  Result := TFile.ReadAllText(AFolder + '\' + Name, TEncoding.UTF8);
end;
```

**Right**

```pascal
function ReadReport(const AFolder: string; ARequest: TWebRequest): string;
begin
  var Name: string := TPath.GetFileName(ARequest.QueryFields.Values['name']);
  Result := TFile.ReadAllText(AFolder + '\' + Name, TEncoding.UTF8);
end;
```

## taint-regex-injection

Tainted data reaches a regular-expression PATTERN -- a catalogued source flows across routines into TRegEx.Create, the static TRegEx.IsMatch / Match / Matches / Replace / Split pattern argument or TPerlRegEx.RegEx (CWE-1333); the input argument is not a sink; TRegEx.Escape / TPerlRegEx.EscapeRegExChars stop the path. OFF by default

The caller writes the pattern. Some patterns keep the program busy for hours on a short text.

Default: OFF, warning. The code uses `Web.HTTPApp, System.RegularExpressions, System.SysUtils, System.Classes`.

**Wrong**

```pascal
function HasWord(const AText: string; ARequest: TWebRequest): Boolean;
begin
  var Word: string := ARequest.QueryFields.Values['word'];
  Result := TRegEx.IsMatch(AText, Word);
end;
```

**Right**

```pascal
function HasWord(const AText: string; ARequest: TWebRequest): Boolean;
begin
  var Word: string := ARequest.QueryFields.Values['word'];
  Result := TRegEx.IsMatch(AText, TRegEx.Escape(Word));
end;
```

## taint-sql-injection

Tainted data reaches an SQL text sink -- a catalogued source (command line, edit control, request) flows across routines into ExecSQL / SQL.Text (CWE-89)

The text comes from outside and becomes part of the SQL statement. A quotation mark in it ends the string, and the rest runs as SQL. A parameter is always only a value.

Default: ON, error. The code uses `FireDAC.Stan.Param, FireDAC.Comp.Client`.

**Wrong**

```pascal
procedure ShowCustomer(AQuery: TFDQuery; const AName: string);
begin
  AQuery.SQL.Text := 'select ID from CUSTOMER where NAME = ''' + AName + '''';
  AQuery.Open;
end;

procedure ShowFromCommandLine(AQuery: TFDQuery);
begin
  ShowCustomer(AQuery, ParamStr(1));
end;
```

**Right**

```pascal
procedure ShowCustomer(AQuery: TFDQuery; const AName: string);
begin
  AQuery.SQL.Text := 'select ID from CUSTOMER where NAME = :NAME';
  AQuery.ParamByName('NAME').AsString := AName;
  AQuery.Open;
end;

procedure ShowFromCommandLine(AQuery: TFDQuery);
begin
  ShowCustomer(AQuery, ParamStr(1));
end;
```

## taint-ssrf

Tainted data reaches the URL of an outgoing HTTP request -- a catalogued source (request field, command line, file, database column) flows across routines into the URL argument of TIdHTTP.Get / Post / Put / Head / Options / Patch, THTTPClient.Get / Post / Put / Head / Options / Patch / Trace / GetRange / GetRequest or TNetHTTPClient.\* (CWE-918 server-side request forgery); only the URL argument is a sink, a fixed URL never fires, and there is no catalogued sanitizer (an allow-list check needs a dl:ok review); the Delete verbs are not catalogued (they collide with System.Delete). OFF by default

The caller chooses which address your server opens. It can name a machine behind your firewall that only the server reaches.

Default: OFF, warning. The code uses `Web.HTTPApp, System.Net.HttpClient, System.SysUtils, System.Classes`.

**Wrong**

```pascal
function LoadPreview(AClient: THTTPClient; ARequest: TWebRequest): string;
begin
  var Address: string := ARequest.QueryFields.Values['url'];
  Result := AClient.Get(Address).ContentAsString;
end;
```

**Right**

```pascal
function LoadPreview(AClient: THTTPClient; ARequest: TWebRequest): string;
begin
  var Kind: string := ARequest.QueryFields.Values['kind'];
  var Address: string := if Kind = 'news' then 'https://www.example.com/news' else 'https://www.example.com/';
  Result := AClient.Get(Address).ContentAsString;
end;
```

## taint-weak-crypto

Text from another machine picks a cipher or decides a certificate check -- a request field or a response body flows across routines into the Indy SSLOptions.CipherList, OpenSSL EVP\_get\_cipherbyname / EVP\_get\_digestbyname or the CNG BCryptOpenAlgorithmProvider algorithm id (CWE-327), or into Indy SSLOptions.VerifyMode / .VerifyDepth, the Accepted result of a TCertificate validation handler, the Result of a TIdX509 verify handler or the WinHTTP / WinInet SECURITY\_FLAGS option (CWE-295). A fixed name never fires; a conversion such as StrToIntDef or StrToBool does not clean the value. tls-verification-disabled reports the fixed off-switches. OFF by default

The other side chooses how strong the encryption is, and it can choose none.

Default: OFF, warning. The code uses `Web.HTTPApp, IdSSLOpenSSL, System.SysUtils, System.Classes`.

**Wrong**

```pascal
procedure PrepareChannel(AHandler: TIdSSLIOHandlerSocketOpenSSL; ARequest: TWebRequest);
begin
  var Ciphers: string := ARequest.QueryFields.Values['ciphers'];
  AHandler.SSLOptions.CipherList := Ciphers;
end;
```

**Right**

```pascal
procedure PrepareChannel(AHandler: TIdSSLIOHandlerSocketOpenSSL);
begin
  AHandler.SSLOptions.CipherList := 'ECDHE+AESGCM';
end;
```

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
