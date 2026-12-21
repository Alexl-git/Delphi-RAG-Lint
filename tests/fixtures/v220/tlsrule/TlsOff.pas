unit TlsOff;

interface

uses
  System.Net.URLClient, System.Net.HttpClient, IdSSLOpenSSL;

type
  TFetcher = class
    FHttp: THTTPClient;
    FSsl: TIdSSLIOHandlerSocketOpenSSL;
    procedure AcceptAll(const Sender: TObject; const ARequest: TURLRequest; const Certificate: TCertificate;
      var Accepted: Boolean);
    procedure AcceptChecked(const Sender: TObject; const ARequest: TURLRequest; const Certificate: TCertificate;
      var Accepted: Boolean);
    procedure RejectAll(const Sender: TObject; const ARequest: TURLRequest; const Certificate: TCertificate;
      var Accepted: Boolean);
    function PeerAlways(Certificate: TIdX509; AOk: Boolean; ADepth, AError: Integer): Boolean;
    function PeerChecked(Certificate: TIdX509; AOk: Boolean; ADepth, AError: Integer): Boolean;
    procedure Wire;
    procedure Harden;
    procedure Loosen;
  end;

procedure OpenLegacy(pHandle: Pointer);
procedure OpenModern(pHandle: Pointer);
procedure CurlOff(pHandle: Pointer);
procedure CurlOn(pHandle: Pointer);

implementation

const
  SECURITY_FLAG_IGNORE_UNKNOWN_CA = $100;

procedure TFetcher.AcceptAll(const Sender: TObject; const ARequest: TURLRequest; const Certificate: TCertificate; // FIRE
  var Accepted: Boolean);
begin
  Accepted := True;
end;

procedure TFetcher.AcceptChecked(const Sender: TObject; const ARequest: TURLRequest; const Certificate: TCertificate;
  var Accepted: Boolean);
begin
  if Certificate.Expiry > Now then
    Accepted := True;
end;

procedure TFetcher.RejectAll(const Sender: TObject; const ARequest: TURLRequest; const Certificate: TCertificate;
  var Accepted: Boolean);
begin
  Accepted := False;
end;

function TFetcher.PeerAlways(Certificate: TIdX509; AOk: Boolean; ADepth, AError: Integer): Boolean; // FIRE
begin
  Result := True;
end;

function TFetcher.PeerChecked(Certificate: TIdX509; AOk: Boolean; ADepth, AError: Integer): Boolean;
begin
  Result := AOk;
end;

procedure TFetcher.Wire;
begin
  FHttp.OnValidateServerCertificate := AcceptChecked;
  FHttp.OnValidateServerCertificate := procedure(const Sender: TObject; const ARequest: TURLRequest; // FIRE
    const Certificate: TCertificate; var Accepted: Boolean)
    begin
      Accepted := True;
    end;
  FSsl.OnVerifyPeer := function(Certificate: TIdX509; AOk: Boolean; ADepth, AError: Integer): Boolean // FIRE
    begin
      Exit(True);
    end;
  FHttp.OnValidateServerCertificate := procedure(const Sender: TObject; const ARequest: TURLRequest;
    const Certificate: TCertificate; var Accepted: Boolean)
    begin
      Accepted := Certificate.Expiry > Now;
    end;
end;

procedure TFetcher.Harden;
begin
  FSsl.SSLOptions.VerifyMode := [sslvrfPeer, sslvrfFailIfNoPeerCert];
  FSsl.SSLOptions.SSLVersions := [sslvTLSv1_2];
  FHttp.SecureProtocols := [THTTPSecureProtocol.TLS12];
end;

procedure TFetcher.Loosen;
begin
  FSsl.SSLOptions.VerifyMode := []; // FIRE
end;

procedure OpenLegacy(pHandle: Pointer);
var
  Flags: Cardinal;
begin
  Flags := SECURITY_FLAG_IGNORE_UNKNOWN_CA; // FIRE
  WinHttpSetOption(pHandle, WINHTTP_OPTION_SECURITY_FLAGS, @Flags, SizeOf(Flags));
  HttpOpenRequest(pHandle, 'GET', '/', nil, nil, nil, INTERNET_FLAG_SECURE or INTERNET_FLAG_IGNORE_CERT_DATE_INVALID, 0); // FIRE
end;

procedure OpenModern(pHandle: Pointer);
var
  Flags: Cardinal;
begin
  Flags := INTERNET_FLAG_SECURE;
  HttpOpenRequest(pHandle, 'GET', '/', nil, nil, nil, INTERNET_FLAG_SECURE, 0);
end;

procedure CurlOff(pHandle: Pointer);
begin
  curl_easy_setopt(pHandle, CURLOPT_SSL_VERIFYPEER, 0); // FIRE
  curl_easy_setopt(pHandle, CURLOPT_SSL_VERIFYHOST, 0); // FIRE
end;

procedure CurlOn(pHandle: Pointer);
begin
  curl_easy_setopt(pHandle, CURLOPT_SSL_VERIFYPEER, 1);
  curl_easy_setopt(pHandle, CURLOPT_SSL_VERIFYHOST, 2);
end;

end.
