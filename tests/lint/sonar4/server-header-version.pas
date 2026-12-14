unit serverheaderversion;

// Fixture of rule server-header-version: a line ending in the FIRE marker comment must report, every other line must stay silent.

interface

implementation

procedure Headers(pResponse: TWebResponse; AResponseInfo: TIdHTTPResponseInfo; pServer: TIdHTTPServer; pConn: TFDConnection);
begin
  AResponseInfo.Server := 'MyApp/2.4.1';  {FIRE}
  pServer.ServerSoftware := 'Indy 10.6';  {FIRE}
  pResponse.SetCustomHeader('Server', 'Apache/2.4.58');  {FIRE}
  pResponse.SetCustomHeader('X-Powered-By', 'Delphi 12.1');  {FIRE}
  AResponseInfo.CustomHeaders.Values['Server'] := 'MyApp 3.0';  {FIRE}
  AResponseInfo.Server := 'MyApp';
  pServer.ServerSoftware := 'Indy';
  pResponse.SetCustomHeader('Server', 'MyApp');
  pConn.Params.Server := 'db1.example.com';
  pConn.Params.Server := '10.0.0.5';
  pResponse.SetCustomHeader('X-Build', 'MyApp/2.4.1');
end;
end.
