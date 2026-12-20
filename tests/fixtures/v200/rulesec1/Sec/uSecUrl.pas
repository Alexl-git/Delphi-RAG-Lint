unit uSecUrl;

{ SEC-006: credentials inside a URL or a literal Authorization header. All values are invented. }

interface

uses
  System.SysUtils, System.Classes, System.Net.HttpClient, IdHTTP;

const
  FEED_URL = 'ftp://admin:pw@host/'; { url-const-bad }

procedure Run(const AUser, APwd, AHost, AToken: string; AHttp: THTTPClient; AId: TIdHTTP; ALines: TStrings);

implementation

procedure Run(const AUser, APwd, AHost, AToken: string; AHttp: THTTPClient; AId: TIdHTTP; ALines: TStrings);
var
  S: string;
begin
  S := 'https://svc:Zq81x@db.internal:8443/api?x=1'; { url-port-bad }
  S := 'amqp://svc:Zq81x@' + AHost; { url-splicedhost-bad }
  AHttp.CustomHeaders['Authorization'] := 'Basic c3ZjOlpxODF4'; { header-index-bad }
  AId.Request.CustomHeaders.Values['Authorization'] := 'Bearer Zq81xZq81xZq81x'; { header-values-bad }
  AId.Request.CustomHeaders.AddValue('Authorization', 'Basic c3ZjOlpxODF4'); { header-addvalue-bad }
  ALines.Add('Authorization: Basic c3ZjOlpxODF4'); { header-line-bad }

  S := 'https://host.internal/path'; { url-plain-near }
  S := 'https://host.internal:8443/a@b'; { url-portat-near }
  S := 'http://' + AUser + ':' + APwd + '@' + AHost; { url-spliced-near }
  S := Format('http://%s:%s@%s/', [AUser, APwd, AHost]); { url-format-near }
  S := 'http://<user>:<password>@<host>/'; { url-angle-near }
  S := 'http://user:password@host/'; { url-placeholder-near }
  S := 'https://${USER}:${PWD}@host/'; { url-macro-near }
  S := '^[a-z]+://[^:]+:[^@]+@'; { url-regex-near }
  S := 'mailto:me@host.internal'; { url-mailto-near }
  S := 'https://me@host.internal/'; { url-useronly-near }
  AHttp.CustomHeaders['Authorization'] := 'Bearer ' + AToken; { header-spliced-near }
  AHttp.CustomHeaders['Accept'] := 'Basic c3ZjOlpxODF4'; { header-other-near }
  ALines.Add('Authorization: Basic '); { header-empty-near }
  ALines.Add('Authorization: Bearer <token>'); { header-placeholder-near }
  S := 'Basic Authentication'; { text-near }
end;

end.
