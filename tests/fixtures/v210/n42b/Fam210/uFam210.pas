unit uFam210;

{ v210 N42B fixture: REST.Client, System.Net.URLClient, SOAP and WinInet rows of rules\taint-sinks.json / taint-sources.json
  (no --config). Stub types stand in for the Embarcadero types the rows name; InternetOpenUrlW is left undeclared (an unresolved bare call, as without the Winapi.WinInet unit in the index). Every asserted line carries a unique marker. }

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

  TRESTClient = class
  public
    BaseURL: string;
  end;

  TRESTResponse = class
  public
    Content: string;
  end;

  TRESTHTTP = class
  public
    procedure Execute(const AMethod: string; AUrl: string; AResponseContent: TObject);
  end;

  TNetHTTPClient = class
  public
    function Execute(const AMethod: string; const AUrl: string): string;
  end;

  TURI = record
    function GetText: string;
    constructor Create(const AURIStr: string);
  end;

  THTTPRIO = class
  public
    URL: string;
    WSDLLocation: string;
  end;

  THTTPReqResp = class
  public
    URL: string;
  end;

  TFam = class
  public
    Request: TWebRequest;
    Rest: TRESTClient;
    Resp: TRESTResponse;
    Http: TRESTHTTP;
    Net: TNetHTTPClient;
    Rio: THTTPRIO;
    Trans: THTTPReqResp;
    procedure RestBaseBad;
    procedure RestBaseConstNear;
    procedure RestHttpBad;
    procedure RestHttpConstNear;
    procedure NetExecBad;
    procedure NetExecConstNear;
    procedure NetExecMethodNear;
    procedure UriBad;
    procedure UriConstNear;
    procedure RioUrlBad;
    procedure RioWsdlBad;
    procedure RioConstNear;
    procedure TransUrlBad;
    procedure WinInetBad;
    procedure WinInetConstNear;
    procedure RestSourceBad;
  end;

implementation

function TStrings.GetValue(const AName: string): string;
begin
  Result:= '';
end;

procedure TRESTHTTP.Execute(const AMethod: string; AUrl: string; AResponseContent: TObject);
begin
end;

function TNetHTTPClient.Execute(const AMethod: string; const AUrl: string): string;
begin
  Result:= AMethod + AUrl;
end;

function TURI.GetText: string;
begin
  Result:= '';
end;

constructor TURI.Create(const AURIStr: string);
begin
end;

procedure TFam.RestBaseBad;
begin
  Rest.BaseURL := Request.QueryFields.Values['b']; { n42b-rest-baseurl-bad }
end;

procedure TFam.RestBaseConstNear;
begin
  Rest.BaseURL := 'https://example.org/api'; { n42b-rest-baseurl-near }
end;

procedure TFam.RestHttpBad;
begin
  Http.Execute('GET', Request.QueryFields.Values['h'], nil); { n42b-resthttp-bad }
end;

procedure TFam.RestHttpConstNear;
begin
  Http.Execute('GET', 'https://example.org/h', nil); { n42b-resthttp-near }
end;

procedure TFam.NetExecBad;
begin
  Net.Execute('GET', Request.QueryFields.Values['n']); { n42b-netexec-bad }
end;

procedure TFam.NetExecConstNear;
begin
  Net.Execute('GET', 'https://example.org/n'); { n42b-netexec-near }
end;

procedure TFam.NetExecMethodNear;
begin
  Net.Execute(Request.QueryFields.Values['m'], 'https://example.org/m'); { n42b-netexec-method-near }
end;

procedure TFam.UriBad;
var
  LUri: TURI;
begin
  LUri:= TURI.Create(Request.QueryFields.Values['u']); { n42b-uri-bad }
end;

procedure TFam.UriConstNear;
var
  LUri: TURI;
begin
  LUri:= TURI.Create('https://example.org/u'); { n42b-uri-near }
end;

procedure TFam.RioUrlBad;
begin
  Rio.URL := Request.QueryFields.Values['r']; { n42b-rio-url-bad }
end;

procedure TFam.RioWsdlBad;
begin
  Rio.WSDLLocation := Request.QueryFields.Values['w']; { n42b-rio-wsdl-bad }
end;

procedure TFam.RioConstNear;
begin
  Rio.URL := 'https://example.org/soap'; { n42b-rio-near }
end;

procedure TFam.TransUrlBad;
begin
  Trans.URL := Request.QueryFields.Values['t']; { n42b-reqresp-url-bad }
end;

procedure TFam.WinInetBad;
begin
  InternetOpenUrlW(nil, PChar(Request.QueryFields.Values['i']), nil); { n42b-wininet-bad }
end;

procedure TFam.WinInetConstNear;
begin
  InternetOpenUrlW(nil, 'https://example.org/i', nil); { n42b-wininet-near }
end;

procedure TFam.RestSourceBad;
begin
  Net.Execute('GET', Resp.Content); { n42b-restsource-bad }
end;

end.
