unit uCryptoSink;

{ Text from an HTTP request that picks a cipher or digest (CWE-327) or decides a certificate check (CWE-295). A line
  marked HIT must carry a taint-weak-crypto finding; every other line must not: a fixed name, a desktop user's choice,
  an unrelated option and an out parameter of a routine that is no certificate handler. }

interface

uses
  System.SysUtils, System.Classes, Vcl.StdCtrls, Web.HTTPApp, IdSSLOpenSSL, IdSSLOpenSSLHeaders, System.Net.URLClient,
  Winapi.WinHTTP, Winapi.WinInet, Winapi.BCrypt;

type
  TCryptoSink = class
  private
    FRequest: TWebRequest;
  public
    procedure CipherList(const ARequest: TWebRequest; const AIO: TIdSSLIOHandlerSocketOpenSSL);
    procedure CipherListFixed(const AIO: TIdSSLIOHandlerSocketOpenSSL);
    procedure CipherListDesktop(const AEdit: TEdit; const AIO: TIdSSLIOHandlerSocketOpenSSL);
    procedure EvpByName(const ARequest: TWebRequest);
    procedure EvpFixed;
    procedure CngAlgorithm(const ARequest: TWebRequest);
    procedure CngFixed;
    procedure Verify(const ARequest: TWebRequest; const AIO: TIdSSLIOHandlerSocketOpenSSL);
    procedure VerifyFixed(const AIO: TIdSSLIOHandlerSocketOpenSSL);
    procedure ValidateCert(const Sender: TObject; const ARequest: TURLRequest; const Certificate: TCertificate;
      var Accepted: Boolean);
    procedure ValidateCertChecked(const Sender: TObject; const ARequest: TURLRequest; const Certificate: TCertificate;
      var Accepted: Boolean);
    procedure NotACertificate(var Accepted: Boolean);
    function VerifyPeer(Certificate: TIdX509; AOk: Boolean; ADepth, AError: Integer): Boolean;
    function VerifyPeerChecked(Certificate: TIdX509; AOk: Boolean; ADepth, AError: Integer): Boolean;
    procedure WinHttpFlags(const ARequest: TWebRequest; const AHandle: Pointer);
    procedure WinHttpAgent(const ARequest: TWebRequest; const AHandle: Pointer);
    procedure WinInetFlags(const ARequest: TWebRequest; const AHandle: Pointer);
  end;

implementation

procedure TCryptoSink.CipherList(const ARequest: TWebRequest; const AIO: TIdSSLIOHandlerSocketOpenSSL);
begin
  AIO.SSLOptions.CipherList := ARequest.ContentFields.Values['ciphers']; // HIT
end;

procedure TCryptoSink.CipherListFixed(const AIO: TIdSSLIOHandlerSocketOpenSSL);
begin
  AIO.SSLOptions.CipherList := 'ECDHE-RSA-AES256-GCM-SHA384';
end;

procedure TCryptoSink.CipherListDesktop(const AEdit: TEdit; const AIO: TIdSSLIOHandlerSocketOpenSSL);
begin
  AIO.SSLOptions.CipherList := AEdit.Text;
end;

procedure TCryptoSink.EvpByName(const ARequest: TWebRequest);
var
  LName: AnsiString;
begin
  LName := AnsiString(ARequest.ContentFields.Values['cipher']);
  EVP_get_cipherbyname(PAnsiChar(LName)); // HIT
  EVP_get_digestbyname(PAnsiChar(AnsiString(ARequest.ContentFields.Values['digest']))); // HIT
end;

procedure TCryptoSink.EvpFixed;
begin
  EVP_get_cipherbyname('aes-256-gcm');
  EVP_get_digestbyname('sha256');
end;

procedure TCryptoSink.CngAlgorithm(const ARequest: TWebRequest);
var
  LAlg: Pointer;
begin
  BCryptOpenAlgorithmProvider(LAlg, PWideChar(ARequest.ContentFields.Values['alg']), nil, 0); // HIT
end;

procedure TCryptoSink.CngFixed;
var
  LAlg: Pointer;
begin
  BCryptOpenAlgorithmProvider(LAlg, 'AES', nil, 0);
end;

procedure TCryptoSink.Verify(const ARequest: TWebRequest; const AIO: TIdSSLIOHandlerSocketOpenSSL);
begin
  AIO.SSLOptions.VerifyDepth := StrToIntDef(ARequest.ContentFields.Values['depth'], 9); // HIT
  AIO.SSLOptions.VerifyMode := TIdSSLVerifyModeSet(Byte(StrToIntDef(ARequest.ContentFields.Values['mode'], 1))); // HIT
end;

procedure TCryptoSink.VerifyFixed(const AIO: TIdSSLIOHandlerSocketOpenSSL);
begin
  AIO.SSLOptions.VerifyDepth := 9;
  AIO.SSLOptions.VerifyMode := [sslvrfPeer, sslvrfFailIfNoPeerCert];
end;

procedure TCryptoSink.ValidateCert(const Sender: TObject; const ARequest: TURLRequest; const Certificate: TCertificate;
  var Accepted: Boolean);
begin
  Accepted := StrToBool(FRequest.ContentFields.Values['trust']); // HIT
end;

procedure TCryptoSink.ValidateCertChecked(const Sender: TObject; const ARequest: TURLRequest; const Certificate: TCertificate;
  var Accepted: Boolean);
begin
  Accepted := Certificate.Expiry > Now;
end;

procedure TCryptoSink.NotACertificate(var Accepted: Boolean);
begin
  Accepted := StrToBool(FRequest.ContentFields.Values['accepted']);
end;

function TCryptoSink.VerifyPeer(Certificate: TIdX509; AOk: Boolean; ADepth, AError: Integer): Boolean;
begin
  Result := StrToBool(FRequest.ContentFields.Values['peer']); // HIT
end;

function TCryptoSink.VerifyPeerChecked(Certificate: TIdX509; AOk: Boolean; ADepth, AError: Integer): Boolean;
begin
  Result := AOk and (ADepth < 9);
end;

procedure TCryptoSink.WinHttpFlags(const ARequest: TWebRequest; const AHandle: Pointer);
var
  LFlags: Cardinal;
begin
  LFlags := StrToIntDef(ARequest.ContentFields.Values['flags'], 0);
  WinHttpSetOption(AHandle, WINHTTP_OPTION_SECURITY_FLAGS, @LFlags, SizeOf(LFlags)); // HIT
end;

procedure TCryptoSink.WinHttpAgent(const ARequest: TWebRequest; const AHandle: Pointer);
var
  LAgent: string;
begin
  LAgent := ARequest.ContentFields.Values['agent'];
  WinHttpSetOption(AHandle, WINHTTP_OPTION_USER_AGENT, PChar(LAgent), Length(LAgent));
end;

procedure TCryptoSink.WinInetFlags(const ARequest: TWebRequest; const AHandle: Pointer);
var
  LFlags: Cardinal;
begin
  LFlags := StrToIntDef(ARequest.ContentFields.Values['flags'], 0);
  InternetSetOption(AHandle, INTERNET_OPTION_SECURITY_FLAGS, @LFlags, SizeOf(LFlags)); // HIT
end;

end.