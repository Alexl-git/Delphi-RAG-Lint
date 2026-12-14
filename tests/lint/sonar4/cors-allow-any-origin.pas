unit corsallowanyorigin;

// Fixture of rule cors-allow-any-origin: a line ending in the FIRE marker comment must report, every other line must stay silent.

interface

implementation

procedure Headers(pResponse: TWebResponse; pInfo: TIdHTTPResponseInfo; const pOrigin: string);
begin
  pResponse.SetCustomHeader('Access-Control-Allow-Origin', '*');  {FIRE}
  pInfo.CustomHeaders.AddValue('access-control-allow-origin', '*');  {FIRE}
  pInfo.CustomHeaders.Add('Access-Control-Allow-Origin: *');  {FIRE}
  pResponse.CustomHeaders.Values['Access-Control-Allow-Origin'] := '*';  {FIRE}
  THorse.Use(HorseCORS.AllowedOrigin('*'));  {FIRE}
  pResponse.SetCustomHeader('Access-Control-Allow-Origin', 'https://app.example.com');
  pResponse.SetCustomHeader('Access-Control-Allow-Origin', pOrigin);
  pResponse.SetCustomHeader('Access-Control-Allow-Methods', '*');
  pInfo.CustomHeaders.Add('Access-Control-Allow-Origin: https://app.example.com');
  THorse.Use(HorseCORS.AllowedOrigin('https://app.example.com'));
end;
end.
