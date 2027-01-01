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

**Delphi 5**

TArray came with Delphi 2009. In older versions declare the type: `type TValues = array of Integer`, with the element type that you need.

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

A routine that adds a response cookie (Cookies.Add, TIdCookie.Create) and never mentions Secure or HttpOnly: the missing flag(s) are named (CWE-614 / CWE-1004)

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

**Delphi 5**

Anonymous methods came with Delphi 2009. In older versions pass a method: `type TWork = procedure of object`.

## file-exists-toctou

FileExists / DirectoryExists followed by opening the same path is a check-then-use race (CWE-367): open it inside try..except and handle EFOpenError instead.

The file can be deleted, renamed or locked between the check and the open. The open then raises although the check said that all is well.

Default: OFF, hint. The code uses `System.SysUtils, System.Classes`.

**Wrong**

```pascal
procedure LoadSettings(const AFileName: string; ALines: TStrings);
begin
  if FileExists(AFileName) then
    ALines.LoadFromFile(AFileName, TEncoding.UTF8);
end;
```

**Right**

```pascal
type
  ENoSettings = class(Exception);

procedure LoadSettings(const AFileName: string; ALines: TStrings);
begin
  try
    ALines.LoadFromFile(AFileName, TEncoding.UTF8);
  except
    on EFOpenError do
      raise ENoSettings.Create('No settings file: ' + AFileName);
  end;
end;
```

**Delphi 5**

TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows.

## fixed-cipher-iv

A constant initialisation vector (string literal, BytesOf of a literal or a name from a const section of the unit) passed to Cipher.Init(Key, Bits, IV), SetIV / InitIV or assigned to .IV, in a unit that mentions a cipher (CWE-329)

With a constant initialisation vector the same text always encrypts to the same bytes. An observer sees which messages are equal and can attack their common beginning.

Default: ON, warning.

**Wrong**

```pascal
type
  TCipher = class
  public
    procedure Init(const AKey: array of Byte; ABits: Integer; const AIV: string); virtual; abstract;
  end;

procedure StartEncryption(ACipher: TCipher; const AKey: array of Byte);
begin
  ACipher.Init(AKey, 256, 'abcdefgh12345678');
end;
```

**Right**

```pascal
type
  TCipher = class
  public
    procedure Init(const AKey: array of Byte; ABits: Integer; const AIV: string); virtual; abstract;
  end;

procedure StartEncryption(ACipher: TCipher; const AKey: array of Byte; const AFreshIV: string);
begin
  ACipher.Init(AKey, 256, AFreshIV);
end;
```

## fixed-random-seed

RandSeed set to a constant -- Random becomes predictable (CWE-336). Fine for tests/simulations; use Randomize (and a CSPRNG for secrets) otherwise.

A constant seed gives the same sequence in every run. Whoever knows one run knows the codes of all others.

Default: ON, info.

**Wrong**

```pascal
procedure PrepareCodes;
begin
  RandSeed := 1;
end;
```

**Right**

```pascal
procedure PrepareCodes;
begin
  Randomize;
end;
```

## hardcoded-absolute-path

A hardcoded ABSOLUTE root -- a drive letter or a UNC lead. A COMPLETE path reaching a file/directory/ini/dataset-location sink reports at warning; a bare root at info; a literal reaching NO modelled sink at info, for review (a relative path and a bare file name + extension are allowed)

A fixed drive and folder exist on the machine of the author. Elsewhere the call fails, or the program has no right to write there.

Default: OFF, info. The code uses `System.SysUtils, System.Classes, System.IOUtils`.

**Wrong**

```pascal
procedure WriteReport(const AText: string);
begin
  TFile.WriteAllText('C:\Reports\summary.txt', AText, TEncoding.UTF8);
end;
```

**Right**

```pascal
procedure WriteReport(const AFolder, AText: string);
begin
  TFile.WriteAllText(TPath.Combine(AFolder, 'summary.txt'), AText, TEncoding.UTF8);
end;
```

**Delphi 5**

TPath and TFile came with Delphi 2010. In older versions ask Windows for the folder with SHGetSpecialFolderPath of the unit ShlObj, and write the text with a TStringList.

## hardcoded-connection-string

Hardcoded connection string -- embeds credentials / environment coupling (CWE-798); load it from config.

A connection string in the source holds the server name and often the password. Everybody with the executable can read it, and moving the database needs a new build.

Default: ON, warning. The code uses `FireDAC.Comp.Client`.

**Wrong**

```pascal
procedure Connect(AConnection: TFDConnection);
begin
  AConnection.ConnectionString := 'DriverID=MSSQL;Server=db01;User_Name=app;Password=hunter2';
  AConnection.Connected := True;
end;
```

**Right**

```pascal
procedure Connect(AConnection: TFDConnection; const AConnectionString: string);
begin
  AConnection.ConnectionString := AConnectionString;
  AConnection.Connected := True;
end;
```

## hardcoded-credential

Hardcoded credential -- a secret-like const is set to a string literal (CWE-798); load it from config/secret store.

A password in the source can be read from the executable and from the version history. It cannot be changed without a new release.

Default: ON, warning.

**Wrong**

```pascal
type
  TSettings = record
    Password: string;
  end;

procedure FillDefaults(var ASettings: TSettings);
begin
  ASettings.Password := 'Summer2024!';
end;
```

**Right**

```pascal
type
  TSettings = record
    Password: string;
  end;

procedure FillDefaults(var ASettings: TSettings; const AStoredPassword: string);
begin
  ASettings.Password := AStoredPassword;
end;
```

## hardcoded-crypto-key

A literal (or a const bound to one) used as the key of an HMAC or of a DCP / Indy cipher: the key ships in the binary. IVs and keys from parameters, fields or calls are not reported

A key in the source can be read from the executable. Everybody who has the program can sign messages.

Default: OFF, warning. The code uses `System.Hash`.

**Wrong**

```pascal
function Sign(const AText: string): string;
begin
  Result := THashSHA2.GetHMAC(AText, 'k9!mQ2#zT7pL');
end;
```

**Right**

```pascal
function Sign(const AText, AKey: string): string;
begin
  Result := THashSHA2.GetHMAC(AText, AKey);
end;
```

## hardcoded-ip-address

Hardcoded IP address -- ties the code to one host/network; read it from config.

An address in the source ties the program to one network. A new server or a test system needs a new build.

Default: ON, info.

**Wrong**

```pascal
function ServerAddress: string;
begin
  Result := '192.168.10.25';
end;
```

**Right**

```pascal
function ServerAddress(const AConfigured: string): string;
begin
  Result := AConfigured;
end;
```

## homoglyph-identifier

Identifier that mixes Latin letters with look-alike Cyrillic or Greek letters

A Cyrillic letter looks exactly like a Latin one, but makes another name. A reader sees one variable where the compiler sees two.

Default: ON, warning.

**Wrong**

```pascal
procedure Count;
var
  Total: Integer;
begin
  // The "o" in this name is the Cyrillic letter U+043E.
  Total := 0;
  Writeln(Total);
end;
```

**Right**

```pascal
procedure Count;
var
  Total: Integer;
begin
  Total := 0;
  Writeln(Total);
end;
```

## insecure-temp-file

File written to a hardcoded temp path (\\Temp\\, C:\\Temp) -- predictable/insecure location

A fixed name in a shared folder can be guessed. Another program can read the file or put its own content there first.

Default: ON, warning. The code uses `System.SysUtils, System.Classes, System.IOUtils`.

**Wrong**

```pascal
procedure Save(ALines: TStrings);
begin
  ALines.SaveToFile('C:\Temp\report.txt', TEncoding.UTF8);
end;
```

**Right**

```pascal
procedure Save(ALines: TStrings);
begin
  ALines.SaveToFile(TPath.GetTempFileName, TEncoding.UTF8);
end;
```

**Delphi 5**

TPath and TFile came with Delphi 2010. In older versions call GetTempPath and GetTempFileName of the unit Windows. GetTempFileName creates the file and returns a name that nobody else has.

## invisible-char

Invisible or zero-width character in the source text

A zero-width character cannot be seen in the editor. Two texts look the same and compare as different.

Default: ON, warning.

**Wrong**

```pascal
// The literal contains U+200B between the two words.
const
  TITLE = 'Order list';
```

**Right**

```pascal
const
  TITLE = 'Order list';
```

## kdf-low-iterations

PBKDF2 with fewer than 10000 iterations (CWE-916) is cheap to brute-force: use at least 600000 for PBKDF2-HMAC-SHA256, or a memory-hard KDF (bcrypt / scrypt / Argon2).

Every guess of a password costs the attacker these iterations. With a few hundred, billions of guesses are cheap.

Default: OFF, warning.

**Wrong**

```pascal
type
  TdxPBKDF2 = class
    class function DeriveKey(const APassword, ASalt: string; AIterations, ALength: Integer): string; static;
  end;

class function TdxPBKDF2.DeriveKey(const APassword, ASalt: string; AIterations, ALength: Integer): string;
begin
  Result := Copy(APassword + ASalt, AIterations, ALength);
end;

function MakeKey(const APassword, ASalt: string): string;
begin
  Result := TdxPBKDF2.DeriveKey(APassword, ASalt, 1000, 32);
end;
```

**Right**

```pascal
const
  ITERATIONS = 600000;

type
  TdxPBKDF2 = class
    class function DeriveKey(const APassword, ASalt: string; AIterations, ALength: Integer): string; static;
  end;

class function TdxPBKDF2.DeriveKey(const APassword, ASalt: string; AIterations, ALength: Integer): string;
begin
  Result := Copy(APassword + ASalt, AIterations, ALength);
end;

function MakeKey(const APassword, ASalt: string): string;
begin
  Result := TdxPBKDF2.DeriveKey(APassword, ASalt, ITERATIONS, 32);
end;
```

**Delphi 5**

The directive `static` came with Delphi 2006. In older versions leave it out: a class function works without it.

## loadlibrary-relative-name

LoadLibrary with a bare DLL name is searched for in the application/current directory (DLL hijack, CWE-427) -- load by full path (ExtractFilePath(ParamStr(0)) + name) or use a KnownDLL.

Windows searches several folders for a bare DLL name. A file of that name placed in one of them is loaded and runs with the rights of your program.

Default: ON, warning. The code uses `Winapi.Windows, System.SysUtils`.

**Wrong**

```pascal
function LoadPlugin: HMODULE;
begin
  Result := LoadLibrary('plugin.dll');
end;
```

**Right**

```pascal
function LoadPlugin: HMODULE;
begin
  Result := LoadLibrary(PChar(ExtractFilePath(ParamStr(0)) + 'plugin.dll'));
end;
```

## named-pipe-default-security

CreateNamedPipe with no security attributes, or with a nil security descriptor: the default one lets every user read the pipe (CWE-276). A pipe that is only inbound is a hint

With no security attributes the pipe gets the default access list, which lets every user on the machine read it.

Default: ON, warning. The code uses `Winapi.Windows`.

**Wrong**

```pascal
function OpenPipe: THandle;
begin
  Result := CreateNamedPipe('\\.\pipe\orders', PIPE_ACCESS_DUPLEX, PIPE_TYPE_BYTE,
    1, 4096, 4096, 0, nil);
end;
```

**Right**

```pascal
function OpenPipe(const ASecurity: TSecurityAttributes): THandle;
begin
  Result := CreateNamedPipe('\\.\pipe\orders', PIPE_ACCESS_DUPLEX, PIPE_TYPE_BYTE,
    1, 4096, 4096, 0, @ASecurity);
end;
```

## network-client-without-timeout

Network client created without any timeout set -- a stalled peer blocks the caller indefinitely

A server that stops answering keeps the calling thread waiting: an Indy client has no limit of its own. In a service the threads run out one by one.

Default: ON, warning. The code uses `IdHTTP`.

**Wrong**

```pascal
function Fetch(const AUrl: string): string;
var
  Client: TIdHTTP;
begin
  Client := TIdHTTP.Create(nil);
  try
    Result := Client.Get(AUrl);
  finally
    Client.Free;
  end;
end;
```

**Right**

```pascal
const
  TIMEOUT_MS = 10000;

function Fetch(const AUrl: string): string;
var
  Client: TIdHTTP;
begin
  Client := TIdHTTP.Create(nil);
  try
    Client.ConnectTimeout := TIMEOUT_MS;
    Client.ReadTimeout := TIMEOUT_MS;
    Result := Client.Get(AUrl);
  finally
    Client.Free;
  end;
end;
```

## password-hash-no-salt

Password hashed without a salt (CWE-759) -- equal passwords give equal hashes and one rainbow table cracks them all; use a password KDF (PBKDF2, bcrypt, scrypt, Argon2) with a random per-user salt.

Equal passwords give equal hashes, and one precomputed table cracks all of them.

Default: ON, warning. The code uses `System.Hash`.

**Wrong**

```pascal
function StoredHash(const APassword: string): string;
begin
  Result := THashSHA2.GetHashString(APassword);
end;
```

**Right**

```pascal
function StoredHash(const APassword, ASalt: string): string;
begin
  Result := THashSHA2.GetHMAC(APassword, ASalt);
end;
```

## path-traversal

Concatenated path passed to a file API -- path traversal risk

A name such as ..\..\secret.txt leaves the folder that was meant. Whoever chooses the name chooses the file.

Default: ON, warning. The code uses `System.SysUtils, System.IOUtils`.

**Wrong**

```pascal
function OpenDocument(const AName: string): THandle;
begin
  Result := FileOpen('docs\' + AName, fmOpenRead or fmShareDenyWrite);
end;
```

**Right**

```pascal
function OpenDocument(const AName: string): THandle;
begin
  Result := FileOpen(TPath.Combine('docs', ExtractFileName(AName)), fmOpenRead or fmShareDenyWrite);
end;
```

**Delphi 5**

TPath came with Delphi 2010. In older versions use ExtractFileName, ExpandFileName and `IncludeTrailingBackslash(Folder) + Name`.

## predictable-cipher-iv

Predictable initialisation vector (CWE-329) -- an IV filled from System.Random or reusing the key can be guessed, which breaks CBC / CTR / GCM; fill the IV from a CSPRNG (RAND\_bytes, BCryptGenRandom) per message.

System.Random is a simple formula. Whoever sees a few values can compute the next vector and attack the encrypted data.

Default: ON, warning.

**Wrong**

```pascal
procedure FillVector(var AIV: array of Byte);
var
  I: Integer;
begin
  for I := 0 to High(AIV) do
    AIV[I] := Random(256);
end;
```

**Right**

```pascal
unit Ex_predictable_cipher_iv;

interface

procedure FillVector(var AIV: array of Byte);

implementation

uses
  System.SysUtils;

function RandomBytes(var ABuffer: Byte; ACount: Integer): Integer; cdecl;
  external 'libcrypto-3-x64.dll' name 'RAND_bytes';

procedure FillVector(var AIV: array of Byte);
begin
  if RandomBytes(AIV[0], Length(AIV)) <> 1 then
    raise EInvalidOpException.Create('No random data');
end;

end.
```

## privileged-action-without-check

A privileged action named in the authorization block of the lint configuration is reached from an entry routine with none of the configured checks on the way (CWE-862). Needs --db and the configuration; reports nothing without them. lint-all only

An action that only some users may run is reached without the check. Everybody who finds the menu item can run it. The lint configuration names the actions and the checks. Checked with this lint configuration: `{"authorization": {"checks": ["CheckRight"], "actions": ["DeleteCustomer"], "handlers": ["DeleteClick"]}}`.

Default: OFF, warning. The code uses `System.Classes`.

**Wrong**

```pascal
type
  TAdmin = class
  public
    procedure CheckRight;
    procedure DeleteCustomer;
    procedure DeleteClick(Sender: TObject);
  end;

procedure TAdmin.CheckRight;
begin
  Writeln('right checked');
end;

procedure TAdmin.DeleteCustomer;
begin
  Writeln('deleted');
end;

procedure TAdmin.DeleteClick(Sender: TObject);
begin
  DeleteCustomer;
end;
```

**Right**

```pascal
type
  TAdmin = class
  public
    procedure CheckRight;
    procedure DeleteCustomer;
    procedure DeleteClick(Sender: TObject);
  end;

procedure TAdmin.CheckRight;
begin
  Writeln('right checked');
end;

procedure TAdmin.DeleteCustomer;
begin
  Writeln('deleted');
end;

procedure TAdmin.DeleteClick(Sender: TObject);
begin
  CheckRight;
  DeleteCustomer;
end;
```

## process-bare-exe-name

Process started by a bare executable name (CWE-426) -- the PATH and the current directory are searched, so a planted program can run instead; pass a full path.

Windows searches the current folder and the PATH for a bare name. A file of that name placed there runs instead of the intended program.

Default: ON, warning. The code uses `Winapi.Windows, Winapi.ShellAPI, System.SysUtils`.

**Wrong**

```pascal
procedure OpenEditor;
begin
  ShellExecute(0, 'open', 'notepad.exe', nil, nil, SW_SHOWNORMAL);
end;
```

**Right**

```pascal
procedure OpenEditor;
begin
  ShellExecute(0, 'open', PChar(GetEnvironmentVariable('windir') + '\notepad.exe'), nil, nil, SW_SHOWNORMAL);
end;
```

## random-without-randomize

Random is used but the project never calls Randomize

Without Randomize the sequence starts the same way in every run. The "random" value is the same after each start.

Default: ON, info.

**Wrong**

```pascal
function Roll: Integer;
begin
  Result := Random(6) + 1;
end;
```

**Right**

```pascal
function Roll: Integer;
begin
  Result := Random(6) + 1;
end;

procedure Start;
begin
  Randomize;
end;
```

## regex-redos-literal

A literal regular expression with a repeated group that contains a repetition, or a repeated group with two identical alternatives (catastrophic backtracking, CWE-1333). Atomic groups and possessive quantifiers are exempt

A repetition inside a repeated group can take exponential time on text that almost matches. The program seems to hang.

Default: OFF, warning. The code uses `System.RegularExpressions`.

**Wrong**

```pascal
function IsList(const AText: string): Boolean;
begin
  Result := TRegEx.IsMatch(AText, '^(\d+)+$');
end;
```

**Right**

```pascal
function IsList(const AText: string): Boolean;
begin
  Result := TRegEx.IsMatch(AText, '^\d+$');
end;
```

## root-certificate-added

A certificate is added to the trusted root store

A trusted root certificate lets its owner pose as any server to every program on the machine.

Default: OFF, warning.

**Wrong**

```pascal
procedure Install(ACertificate: PCCERT_CONTEXT);
var
  Store: HCERTSTORE;
begin
  Store := CertOpenSystemStore(0, 'ROOT');
  CertAddCertificateContextToStore(Store, ACertificate, CERT_STORE_ADD_NEW, nil);
  CertCloseStore(Store, 0);
end;
```

**Right**

```pascal
procedure Install(ACertificate: PCCERT_CONTEXT);
var
  Store: HCERTSTORE;
begin
  Store := CertOpenSystemStore(0, 'MY');
  CertAddCertificateContextToStore(Store, ACertificate, CERT_STORE_ADD_NEW, nil);
  CertCloseStore(Store, 0);
end;
```

## rsa-key-too-short

An RSA key generated with a literal size below 2048 bits: RSA\_generate\_key / RSA\_generate\_key\_ex, EVP\_PKEY\_CTX\_set\_rsa\_keygen\_bits, Generate\*RSA\*Key\* calls, BCryptGenerateKeyPair in a unit that names BCRYPT\_RSA, or an RSA...Bits / Size / Length assignment (CWE-326)

RSA keys below 2048 bits can be factored with affordable hardware.

Default: ON, warning.

**Wrong**

```pascal
type
  TKeyPair = record
    RsaKeyBits: Integer;
  end;

procedure Configure(var AKey: TKeyPair);
begin
  AKey.RsaKeyBits := 1024;
end;
```

**Right**

```pascal
type
  TKeyPair = record
    RsaKeyBits: Integer;
  end;

procedure Configure(var AKey: TKeyPair);
const
  KEY_BITS = 3072;
begin
  AKey.RsaKeyBits := KEY_BITS;
end;
```

## rsa-weak-padding

RSA encryption without OAEP (CWE-780) -- PKCS#1 v1.5 encryption padding is open to padding-oracle attacks and no padding is textbook RSA; use RSA\_PKCS1\_OAEP\_PADDING.

PKCS#1 v1.5 encryption padding lets an attacker who sees the error messages decrypt data step by step.

Default: ON, warning.

**Wrong**

```pascal
const
  RSA_PKCS1_PADDING = 1;

type
  TRsaEncrypt = function(ALength: Integer; AFrom, ATo: PByte; AKey: Pointer; APadding: Integer): Integer; cdecl;

function EncryptKey(AEncrypt: TRsaEncrypt; ALength: Integer; AFrom, ATo: PByte; AKey: Pointer): Integer;
begin
  Result := AEncrypt(ALength, AFrom, ATo, AKey, RSA_PKCS1_PADDING);
end;
```

**Right**

```pascal
const
  RSA_PKCS1_OAEP_PADDING = 4;

type
  TRsaEncrypt = function(ALength: Integer; AFrom, ATo: PByte; AKey: Pointer; APadding: Integer): Integer; cdecl;

function EncryptKey(AEncrypt: TRsaEncrypt; ALength: Integer; AFrom, ATo: PByte; AKey: Pointer): Integer;
begin
  Result := AEncrypt(ALength, AFrom, ATo, AKey, RSA_PKCS1_OAEP_PADDING);
end;
```

## secret-in-config-file

A line of a configuration file next to the sources (.ini, .json, .dproj, .env, .cfg, .config, .properties, .yaml) holds a value with the shape of a known secret (AWS key id, GitHub / Slack / Stripe / Google token, PEM private key header); documentation placeholders are not reported (CWE-798)

A token in a configuration file next to the sources goes into the repository and every copy of it. Removing it later does not help: it has to be revoked.

Default: ON, warning.

**Wrong**

```pascal
function ConfigFileName: string;
begin
  Result := 'deploy.ini';
end;
```

```ini
[aws]
access_key_id=AKIAQ7M2XK4PLD9RT5VB
```

**Right**

```pascal
function ConfigFileName: string;
begin
  Result := 'deploy.ini';
end;
```

```ini
[aws]
; taken from the environment variable AWS_ACCESS_KEY_ID
access_key_id=
```

## secret-literal-value

A string literal whose VALUE has the shape of a known secret (AWS key id, GitHub / Slack / Stripe / Google token, PEM private key header), whatever the name it is assigned to. Documentation placeholders (EXAMPLE, a repeated character) are not reported

A key in the source is in every copy of the repository and in the exe. Removing it later does not help: it has to be revoked.

Default: ON, warning. The code uses `System.SysUtils`.

**Wrong**

```pascal
function AccessKeyId: string;
begin
  Result := 'AKIAQ7M2XK4PLD9RT5VB';
end;
```

**Right**

```pascal
function AccessKeyId: string;
begin
  Result := GetEnvironmentVariable('AWS_ACCESS_KEY_ID');
end;
```

## secret-read-not-decrypted

A secret-named key (Password, Token, ApiKey ...) read from a file (ReadString, GetValue, Values\[..]) in a unit that calls no decryption (decrypt, DPAPI, AES, cipher, base64): the file holds it in plain text (CWE-798)

A password read as it is was stored as it is. Everybody who can read the file has it.

Default: OFF, warning. The code uses `System.IniFiles`.

**Wrong**

```pascal
unit Settings;

interface

uses
  System.IniFiles;

function ReadPassword(AIni: TIniFile): string;

implementation

function ReadPassword(AIni: TIniFile): string;
begin
  Result := AIni.ReadString('database', 'Password', '');
end;

end.
```

**Right**

```pascal
unit Settings;

interface

uses
  System.IniFiles;

function ReadPassword(AIni: TIniFile): string;

implementation

function Decrypt(const AText: string): string;
begin
  Result := AText;
end;

function ReadPassword(AIni: TIniFile): string;
begin
  Result := Decrypt(AIni.ReadString('database', 'Password', ''));
end;

end.
```

## secret-value-in-config-file

A line of a configuration file next to the sources (.ini, .json, .dproj, .env, .cfg, .config, .properties, .yaml) whose KEY names a secret (Password, Pwd, Secret, Token, ApiKey, PrivateKey ...) and whose value is plain text; a password in a connection string counts. Empty, placeholder, reference (${VAR}), encrypted or hashed values are not reported (CWE-798)

A password in a configuration file next to the sources goes into the repository and every copy of it.

Default: OFF, warning.

**Wrong**

```pascal
function ConfigFileName: string;
begin
  Result := 'deploy.ini';
end;
```

```ini
[database]
password=hunter2
```

**Right**

```pascal
function ConfigFileName: string;
begin
  Result := 'deploy.ini';
end;
```

```ini
[database]
; the installer asks for the password and stores it in the credential manager
password=
```

## seeded-csprng

Random generator seeded with a constant (CWE-336) -- every key, IV, salt or token it produces is reproducible; let the CSPRNG seed itself from the system (RAND\_poll, RandomSeed without arguments, BCryptGenRandom).

A constant seed makes the generator produce the same values on every run, so every key or token made from them can be guessed.

Default: ON, warning.

**Wrong**

```pascal
const
  FIXED_SEED = 12345;

type
  TSecureRandom = class
  private
    FState: Int64;
  public
    procedure SetSeed(ASeed: Int64);
  end;

procedure TSecureRandom.SetSeed(ASeed: Int64);
begin
  FState := ASeed;
end;

procedure Prepare(ARandom: TSecureRandom);
begin
  ARandom.SetSeed(FIXED_SEED);
end;
```

**Right**

```pascal
type
  TSecureRandom = class
  private
    FState: Int64;
  public
    procedure SetSeed(ASeed: Int64);
  end;

procedure TSecureRandom.SetSeed(ASeed: Int64);
begin
  FState := ASeed;
end;

procedure Prepare(ARandom: TSecureRandom; AEntropy: Int64);
begin
  ARandom.SetSeed(AEntropy);
end;
```

## server-header-version

Server header discloses the product version (CWE-200) -- a version number tells an attacker which known flaws to try; send the product name only, or no Server header.

A version number in the Server header tells an attacker which known flaws to try.

Default: ON, warning.

**Wrong**

```pascal
type
  TResponse = class
  private
    FServer: string;
  public
    property Server: string read FServer write FServer;
  end;

procedure Prepare(AResponse: TResponse);
begin
  AResponse.Server := 'OrderService/2.4.1';
end;
```

**Right**

```pascal
type
  TResponse = class
  private
    FServer: string;
  public
    property Server: string read FServer write FServer;
  end;

procedure Prepare(AResponse: TResponse);
begin
  AResponse.Server := 'OrderService';
end;
```

## sql-injection-concat

SQL string concatenated with a variable -- SQL injection risk (CWE-89); use a parameterized query.

Text from the user becomes part of the statement. A quote in a name breaks the query, and crafted input reads or deletes data.

Default: ON, warning. The code uses `System.Classes`.

**Wrong**

```pascal
procedure SelectCustomer(ASQL: TStrings; const AName: string);
begin
  ASQL.Text := 'SELECT ID FROM CUSTOMER WHERE NAME = ''' + AName + '''';
end;
```

**Right**

```pascal
procedure SelectCustomer(ASQL: TStrings);
begin
  ASQL.Text := 'SELECT ID FROM CUSTOMER WHERE NAME = :NAME';
end;
```

## sql-injection-format

Format() with a %s value builds an SQL statement handed to SQL.Text / CommandText / SQL.Add / Open / ExecSQL: bind a value as a parameter, take a name from a fixed list or the schema. Not reported for numeric specifiers only, an identifier position ("%s"), or values wrapped in QuotedStr / IntToStr

Format with %s puts the value into the statement text as it is. Crafted input changes what the statement does.

Default: ON, warning. The code uses `FireDAC.Comp.Client, FireDAC.Stan.Param, Data.DB, System.SysUtils`.

**Wrong**

```pascal
procedure FindCustomer(AQuery: TFDQuery; const AName: string);
begin
  AQuery.SQL.Text := Format('SELECT ID FROM CUSTOMER WHERE NAME = ''%s''', [AName]);
  AQuery.Open;
end;
```

**Right**

```pascal
procedure FindCustomer(AQuery: TFDQuery; const AName: string);
begin
  AQuery.SQL.Text := 'SELECT ID FROM CUSTOMER WHERE NAME = :NAME';
  AQuery.ParamByName('NAME').AsString := AName;
  AQuery.Open;
end;
```

## ssh-host-key-not-checked

SSH host key accepted without a check (CWE-295) -- any machine that answers is taken for the server; keep StrictHostKeyChecking on with a known\_hosts file, or pass the expected host key.

Without the check of the host key any machine that answers is taken for the server, and it receives the password.

Default: OFF, warning.

**Wrong**

```pascal
function Command(const AHost: string): string;
begin
  Result := 'ssh -o StrictHostKeyChecking=no ' + AHost;
end;
```

**Right**

```pascal
function Command(const AHost: string): string;
begin
  Result := 'ssh -o StrictHostKeyChecking=yes ' + AHost;
end;
```

## taint-command-injection

Tainted data reaches a process launch sink -- a catalogued source flows across routines into ShellExecute / CreateProcess / WinExec (CWE-78)

The text comes from outside and becomes part of a command line. A caller who writes "x & del *.*" runs two commands. For a list of files no other program is needed.

Default: OFF, error. The code uses `Winapi.Windows, Winapi.ShellAPI, System.IOUtils`.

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

**Delphi 5**

A variable declared inside the code came with Delphi 10.3. In older versions declare it in the var section of the routine.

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

**Delphi 5**

A variable declared inside the code came with Delphi 10.3. In older versions declare it in the var section of the routine.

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

**Delphi 5**

A variable declared inside the code came with Delphi 10.3. In older versions declare it in the var section of the routine.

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

**Delphi 5**

A variable declared inside the code came with Delphi 10.3. In older versions declare it in the var section of the routine.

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

**Delphi 5**

A variable declared inside the code came with Delphi 10.3. In older versions declare it in the var section of the routine.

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

Default: OFF, warning. The code uses `Web.HTTPApp, System.SysUtils, System.Classes, System.IOUtils`.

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

**Delphi 5**

TPath and TFile came with Delphi 2010. In older versions use ExtractFileName for the name, and read the text with a TStringList.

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

**Delphi 5**

A variable declared inside the code came with Delphi 10.3. In older versions declare it in the var section of the routine. TRegEx came with Delphi XE. Older versions need a library for regular expressions, or a search with Pos and Copy.

## taint-resource-injection

Text names the database a program opens -- a catalogued source (request field, edit box, command line, file, database column) flows across routines into ConnectionString of a FireDAC or ADO connection or Params.Database of a FireDAC connection or definition (CWE-99 resource injection); a fixed name never fires. The FireDAC raw macro writes (AsRaw, Value) stay with taint-sql-injection. OFF by default

The other side chooses which database the program opens, on which server, and with which settings.

Default: OFF, warning. The code uses `FireDAC.Comp.Client, Web.HTTPApp`.

**Wrong**

```pascal
procedure OpenCustomer(AConn: TFDConnection; ARequest: TWebRequest);
begin
  var Name: string := ARequest.QueryFields.Values['db'];
  AConn.Params.Database := Name;
  AConn.Open;
end;
```

**Right**

```pascal
const
  CUSTOMER_DB = 'Customers';

procedure OpenCustomer(AConn: TFDConnection);
begin
  AConn.Params.Database := CUSTOMER_DB;
  AConn.Open;
end;
```

## taint-sql-injection

Tainted data reaches an SQL text sink -- a catalogued source (command line, edit control, request) flows across routines into ExecSQL / SQL.Text (CWE-89)

The text comes from outside and becomes part of the SQL statement. A quotation mark in it ends the string, and the rest runs as SQL. A parameter is always only a value.

Default: OFF, error. The code uses `FireDAC.Stan.Param, FireDAC.Comp.Client`.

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

**Delphi 5**

A variable declared inside the code came with Delphi 10.3. In older versions declare it in the var section of the routine. The `if` expression came with Delphi 13. In older versions use an if statement with two assignments.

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

## tls-verification-disabled

TLS certificate verification is switched off

Without certificate verification anybody on the network can pose as the server and read the traffic.

Default: ON, warning.

**Wrong**

```pascal
type
  TVerifyModes = set of (vmPeer, vmClientOnce);

  TSslOptions = class
  private
    FVerifyMode: TVerifyModes;
  public
    property VerifyMode: TVerifyModes read FVerifyMode write FVerifyMode;
  end;

procedure Configure(ASslOptions: TSslOptions);
begin
  ASslOptions.VerifyMode := [];
end;
```

**Right**

```pascal
type
  TVerifyModes = set of (vmPeer, vmClientOnce);

  TSslOptions = class
  private
    FVerifyMode: TVerifyModes;
  public
    property VerifyMode: TVerifyModes read FVerifyMode write FVerifyMode;
  end;

procedure Configure(ASslOptions: TSslOptions);
begin
  ASslOptions.VerifyMode := [vmPeer];
end;
```

## typed-text-in-sql-literal

The text of an edit control stands between quotes of an SQL or filter text: a name with an apostrophe (O'Brien) breaks the statement, and a text made for it changes the statement; use a parameter, in a filter QuotedStr

The user looks for O'Brien. The apostrophe ends the value in the middle of the name, and the statement fails with a syntax error. A text made for it can also change what the statement does.

Default: OFF, warning.

**Wrong**

```pascal
unit Customers.Form;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls, FireDAC.Comp.Client;

type
  TCustomersForm = class(TForm)
    NameEdit: TEdit;
    FindButton: TButton;
    CustomerQuery: TFDQuery;
    procedure FindButtonClick(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TCustomersForm.FindButtonClick(Sender: TObject);
begin
  CustomerQuery.Close;
  CustomerQuery.SQL.Text := 'SELECT ID, CITY FROM CUSTOMER WHERE NAME = ''' + NameEdit.Text + '''';
  CustomerQuery.Open;
end;

end.
```

```dfm
object CustomersForm: TCustomersForm
  Caption = 'Customers'
  Position = poScreenCenter
  object NameEdit: TEdit
    Left = 8
    Top = 8
    Width = 200
    Height = 21
    TabOrder = 0
  end
  object FindButton: TButton
    Left = 8
    Top = 40
    Width = 75
    Height = 25
    Caption = 'Find'
    TabOrder = 1
    OnClick = FindButtonClick
  end
  object CustomerQuery: TFDQuery
    Left = 240
    Top = 8
  end
end
```

**Right**

```pascal
unit Customers.Form;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls, FireDAC.Comp.Client;

type
  TCustomersForm = class(TForm)
    NameEdit: TEdit;
    FindButton: TButton;
    CustomerQuery: TFDQuery;
    procedure FindButtonClick(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TCustomersForm.FindButtonClick(Sender: TObject);
begin
  CustomerQuery.Close;
  CustomerQuery.SQL.Text := 'SELECT ID, CITY FROM CUSTOMER WHERE NAME = :NAME';
  CustomerQuery.ParamByName('NAME').AsString := NameEdit.Text;
  CustomerQuery.Open;
end;

end.
```

```dfm
object CustomersForm: TCustomersForm
  Caption = 'Customers'
  Position = poScreenCenter
  object NameEdit: TEdit
    Left = 8
    Top = 8
    Width = 200
    Height = 21
    TabOrder = 0
  end
  object FindButton: TButton
    Left = 8
    Top = 40
    Width = 75
    Height = 25
    Caption = 'Find'
    TabOrder = 1
    OnClick = FindButtonClick
  end
  object CustomerQuery: TFDQuery
    Left = 240
    Top = 8
  end
end
```

**Delphi 5**

The same with the BDE: TQuery has ParamByName too. For ADO write ADOQuery1.Parameters.ParamByName('NAME').Value := NameEdit.Text. A Filter has no parameters: Table1.Filter := 'NAME = ' + QuotedStr(NameEdit.Text).

## unsafe-shellexecute

A command line built at runtime: WinExec/CreateProcess with a non-literal command, or ShellExecute with runtime parameters, a non-plain verb, or an interpreter as lpFile

A command line built from text lets crafted input add options or another program.

Default: OFF, error. The code uses `Winapi.ShellAPI, Winapi.Windows`.

**Wrong**

```pascal
procedure Compress(const AFolder: string);
begin
  WinExec(PAnsiChar(AnsiString('cmd /c zip -r out.zip ' + AFolder)), SW_HIDE);
end;
```

**Right**

```pascal
procedure OpenFolder(const AFolder: string);
begin
  ShellExecute(0, 'open', PChar(AFolder), nil, nil, SW_SHOWNORMAL);
end;
```

## weak-cipher

Broken cipher or mode (DES, 3DES, RC2, RC4, ECB)

DES, 3DES, RC4 and ECB mode can be broken or leak the structure of the text. Use AES with a chaining or authenticated mode.

Default: ON, warning.

**Wrong**

```pascal
type
  TCipherMode = (cmECB, cmCBC);

  TCipher = class
    CipherMode: TCipherMode;
  end;

procedure Configure(ACipher: TCipher);
begin
  ACipher.CipherMode := cmECB;
end;
```

**Right**

```pascal
type
  TCipherMode = (cmCBC, cmGCM);

  TCipher = class
    CipherMode: TCipherMode;
  end;

procedure Configure(ACipher: TCipher);
begin
  ACipher.CipherMode := cmCBC;
end;
```

## weak-hash-for-secret

Weak hash/cipher (MD5, SHA-1, DES, RC4, SSLv2/3) in a routine that handles a secret (CWE-328, CWE-327) -- use SHA-256+ with a salted KDF (PBKDF2/bcrypt/Argon2) or TLS 1.2+.

MD5 is fast to compute, so a stored password hash made with it can be guessed with billions of tries a second.

Default: ON, warning. The code uses `System.Hash`.

**Wrong**

```pascal
function HashPassword(const APassword: string): string;
begin
  Result := THashMD5.GetHashString(APassword);
end;
```

**Right**

```pascal
function HashPassword(const APassword, ASalt: string): string;
var
  Hash: string;
  I: Integer;
const
  ROUNDS = 100000;
begin
  Hash := ASalt;
  for I := 1 to ROUNDS do
    Hash := THashSHA2.GetHMAC(Hash, APassword);
  Result := Hash;
end;
```

**Delphi 5**

System.Hash came with Delphi XE8; in Delphi 5 use a crypto library that offers PBKDF2.

## weak-hash

MD4 / MD5 / SHA-1 hash (CWE-328) -- collisions are practical, so a signature, token or integrity check built on it can be forged; use SHA-256 or better (THashSHA2). OFF by default: review it, a plain checksum or cache key is fine.

Two different texts with the same SHA-1 or MD5 value can be built on purpose, so the value proves nothing.

Default: OFF, warning. The code uses `System.Hash`.

**Wrong**

```pascal
function Checksum(const AText: string): string;
begin
  Result := THashMD5.GetHashString(AText);
end;
```

**Right**

```pascal
function Checksum(const AText: string): string;
begin
  Result := THashSHA2.GetHashString(AText);
end;
```

## weak-random-for-security

A security-named variable is generated with System.Random (not a CSPRNG)

Random is predictable: from a few values the following ones can be computed. A token made with it can be guessed.

Default: ON, warning. The code uses `System.SysUtils`.

**Wrong**

```pascal
function NewSessionToken: string;
var
  Token: Integer;
begin
  Token := Random(MaxInt);
  Result := IntToHex(Token, 8);
end;
```

**Right**

```pascal
function NewSessionToken: string;
var
  Token: TGUID;
begin
  CreateGUID(Token);
  Result := GUIDToString(Token);
end;
```

## weak-tls-version

A protocol older than TLS 1.2 (SSLv2, SSLv3, TLS 1.0, TLS 1.1) is enabled on an Indy SSLOptions.Method / SSLVersions or a THTTPClient.SecureProtocols

TLS 1.0 and 1.1 have known weaknesses and servers stop accepting them.

Default: ON, warning.

**Wrong**

```pascal
type
  TSslVersion = (sslvTLSv1, sslvTLSv1_2);

  TSslOptions = class
    Method: TSslVersion;
  end;

  THandler = class
    SSLOptions: TSslOptions;
  end;

procedure Configure(AHandler: THandler);
begin
  AHandler.SSLOptions.Method := sslvTLSv1;
end;
```

**Right**

```pascal
type
  TSslVersion = (sslvTLSv1, sslvTLSv1_2);

  TSslOptions = class
    Method: TSslVersion;
  end;

  THandler = class
    SSLOptions: TSslOptions;
  end;

procedure Configure(AHandler: THandler);
begin
  AHandler.SSLOptions.Method := sslvTLSv1_2;
end;
```

## web-route-any-method

Web route accepts every HTTP method (CWE-352) -- a state-changing action reachable by GET can be triggered cross-site; set MethodType to mtGet / mtPost / .. or register THorse.Get / Post instead of All.

A route that accepts every method can change data through a plain link or an image tag on another site.

Default: ON, warning. The code uses `Web.HTTPApp`.

**Wrong**

```pascal
procedure Configure(AAction: TWebActionItem);
begin
  AAction.PathInfo := '/orders/delete';
  AAction.MethodType := mtAny;
end;
```

**Right**

```pascal
procedure Configure(AAction: TWebActionItem);
begin
  AAction.PathInfo := '/orders/delete';
  AAction.MethodType := mtPost;
end;
```

## world-access-dacl

A security descriptor lets every user write to or control a pipe, file or other kernel object: a NULL DACL, an SDDL text that allows Everyone or Anonymous to write, or an access entry for EVERYONE with write rights (CWE-732)

A NULL DACL lets every user of the machine write to the object or take it over.

Default: ON, warning. The code uses `Winapi.Windows`.

**Wrong**

```pascal
procedure Open(var ADescriptor: TSecurityDescriptor);
begin
  InitializeSecurityDescriptor(@ADescriptor, SECURITY_DESCRIPTOR_REVISION);
  SetSecurityDescriptorDacl(@ADescriptor, True, nil, False);
end;
```

**Right**

```pascal
procedure Open(var ADescriptor: TSecurityDescriptor; AOwnerOnly: PACL);
begin
  InitializeSecurityDescriptor(@ADescriptor, SECURITY_DESCRIPTOR_REVISION);
  SetSecurityDescriptorDacl(@ADescriptor, True, AOwnerOnly, False);
end;
```

## writable-executable-memory

Memory requested writable and executable at the same time

Memory that can be written and executed lets an overflow place its own code and run it.

Default: ON, warning. The code uses `Winapi.Windows`.

**Wrong**

```pascal
function Allocate(ASize: NativeUInt): Pointer;
begin
  Result := VirtualAlloc(nil, ASize, MEM_COMMIT, PAGE_EXECUTE_READWRITE);
end;
```

**Right**

```pascal
function Allocate(ASize: NativeUInt): Pointer;
begin
  Result := VirtualAlloc(nil, ASize, MEM_COMMIT, PAGE_READWRITE);
end;
```

## xml-external-entities-enabled

XML external entities / DTD processing enabled (CWE-611, XXE) -- keep resolveExternals False and ProhibitDTD True for untrusted XML.

A document from outside can name files and addresses as entities. The parser then reads them and puts them into the result.

Default: ON, warning. The code uses `Xml.XMLIntf, Winapi.msxml`.

**Wrong**

```pascal
procedure Prepare(const ADocument: IXMLDOMDocument2);
begin
  ADocument.resolveExternals := True;
end;
```

**Right**

```pascal
procedure Prepare(const ADocument: IXMLDOMDocument2);
begin
  ADocument.resolveExternals := False;
end;
```

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
