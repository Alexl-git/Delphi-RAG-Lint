unit uSession;

interface

uses
  Web.HTTPApp, IdCustomHTTPServer;

type
  TRequestInfo = TIdHTTPRequestInfo;

procedure Start(pResponse: TWebResponse);
procedure ReadThem(pRequest: TRequestInfo);

implementation

procedure ReadThem(pRequest: TRequestInfo);
begin
  pRequest.Cookies.AddClientCookies(pRequest.RawCookies);
end;

procedure Start(pResponse: TWebResponse);
var
  Cookie: TCookie;
begin
  Cookie := pResponse.Cookies.Add; // HIT
  Cookie.Name := 'session';
end;

end.
