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
password=Sup3r-Secret-9731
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

Format() with a %s value builds an SQL statement handed to SQL.Text / CommandText / SQL.Add / Open / ExecSQL: bind the value as a parameter. Not reported for numeric specifiers only, an identifier position ("%s"), or values wrapped in QuotedStr / IntToStr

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

## unsafe-shellexecute

A command line built at runtime: WinExec/CreateProcess with a non-literal command, or ShellExecute with runtime parameters, a non-plain verb, or an interpreter as lpFile

A command line built from text lets crafted input add options or another program.

Default: ON, error. The code uses `Winapi.ShellAPI, Winapi.Windows`.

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
