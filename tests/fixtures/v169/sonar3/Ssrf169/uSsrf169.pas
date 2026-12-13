unit uSsrf169;

{ v169 SONAR-3 fixture: taint-ssrf (the Delete verbs are NOT catalogued: the bare name also matches System.Delete(S, I, N) on an unresolved receiver -- measured on ORM3 SERVER) (CWE-918) over the BUILT-IN rules\taint-sinks.json rows (no --config).
  The stub types stand in for the Indy / System.Net.HttpClient types the catalogue rows name, so the
  fixture indexes without a library DB. Every line the test asserts carries a unique marker text. }

interface

type
  TStrings = class
  public
    function GetValue(const AName: string): string;
    property Values[const AName: string]: string read GetValue;
  end;

  TWebRequest = class
  public
    QueryFields: TStrings;
  end;

  TIdHTTP = class
  public
    function Get(const AUrl: string): string;
    function Post(const AUrl: string; const ABody: string): string;
    procedure Delete(const AUrl: string);
  end;

  IHTTPResponse = interface
  end;

  THTTPClient = class
  public
    function Get(const AUrl: string): IHTTPResponse;
    function Head(const AUrl: string): IHTTPResponse;
  end;

  TNetHTTPClient = class
  public
    function Get(const AUrl: string): IHTTPResponse;
  end;

  TNetHTTPRequest = class
  public
    URL: string;
  end;

  TFetcher = class
  public
    Request: TWebRequest;
    Http: TIdHTTP;
    Client: THTTPClient;
    NetClient: TNetHTTPClient;
    NetReq: TNetHTTPRequest;
    procedure IdGetBad;
    procedure IdPostBad;
    procedure IdDeleteNear;
    procedure ClientGetBad;
    procedure ClientHeadBad;
    procedure NetGetBad;
    procedure NetUrlBad;
    procedure IdGetViaHelper;
    procedure Fetch(const AUrl: string);
    procedure IdGetConst;
    procedure IdPostBodyOnly;
    procedure ClientGetConst;
    procedure NetGetConst;
    procedure IdGetLocalConst;
  end;

implementation

function TStrings.GetValue(const AName: string): string;
begin
  Result:= '';
end;

function TIdHTTP.Get(const AUrl: string): string;
begin
  Result:= AUrl;
end;

function TIdHTTP.Post(const AUrl: string; const ABody: string): string;
begin
  Result:= AUrl + ABody;
end;

procedure TIdHTTP.Delete(const AUrl: string);
begin
end;

function THTTPClient.Get(const AUrl: string): IHTTPResponse;
begin
  Result:= nil;
end;

function THTTPClient.Head(const AUrl: string): IHTTPResponse;
begin
  Result:= nil;
end;

function TNetHTTPClient.Get(const AUrl: string): IHTTPResponse;
begin
  Result:= nil;
end;

procedure TFetcher.IdGetBad;
begin
  Http.Get(Request.QueryFields.Values['u']); { ssrf-idhttp-get-bad }
end;

procedure TFetcher.IdPostBad;
begin
  Http.Post(Request.QueryFields.Values['target'], 'x=1'); { ssrf-idhttp-post-bad }
end;

procedure TFetcher.IdDeleteNear;
begin
  Http.Delete(Request.QueryFields.Values['d']); { ssrf-idhttp-delete-near }
end;

procedure TFetcher.ClientGetBad;
begin
  Client.Get(Request.QueryFields.Values['c']); { ssrf-httpclient-get-bad }
end;

procedure TFetcher.ClientHeadBad;
begin
  Client.Head(Request.QueryFields.Values['h']); { ssrf-httpclient-head-bad }
end;

procedure TFetcher.NetGetBad;
begin
  NetClient.Get(Request.QueryFields.Values['n']); { ssrf-nethttpclient-get-bad }
end;

procedure TFetcher.NetUrlBad;
begin
  NetReq.URL := Request.QueryFields.Values['r']; { ssrf-nethttprequest-url-bad }
end;

procedure TFetcher.Fetch(const AUrl: string);
begin
  Http.Get(AUrl); { ssrf-helper-sink }
end;

procedure TFetcher.IdGetViaHelper;
begin
  Fetch(Request.QueryFields.Values['v']); { ssrf-helper-caller }
end;

procedure TFetcher.IdGetConst;
begin
  Http.Get('https://example.org/status'); { ssrf-idhttp-const-near }
end;

procedure TFetcher.IdPostBodyOnly;
begin
  Http.Post('https://example.org/in', Request.QueryFields.Values['b']); { ssrf-idhttp-body-near }
end;

procedure TFetcher.ClientGetConst;
begin
  Client.Get('https://example.org/c'); { ssrf-httpclient-const-near }
end;

procedure TFetcher.NetGetConst;
begin
  NetClient.Get('https://example.org/n'); { ssrf-nethttpclient-const-near }
end;

procedure TFetcher.IdGetLocalConst;
var
  LUrl: string;
begin
  LUrl:= 'https://example.org/local';
  Http.Get(LUrl); { ssrf-idhttp-localconst-near }
end;

end.