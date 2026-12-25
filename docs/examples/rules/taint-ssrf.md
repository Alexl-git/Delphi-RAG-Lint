---
rule: taint-ssrf
units: Web.HTTPApp, System.Net.HttpClient, System.SysUtils, System.Classes
scope: project
---

# taint-ssrf

The caller chooses which address your server opens. It can name a machine behind your firewall that only the server reaches.

## Wrong

```pascal
function LoadPreview(AClient: THTTPClient; ARequest: TWebRequest): string;
begin
  var Address: string := ARequest.QueryFields.Values['url'];
  Result := AClient.Get(Address).ContentAsString;
end;
```

## Right

```pascal
function LoadPreview(AClient: THTTPClient; ARequest: TWebRequest): string;
begin
  var Kind: string := ARequest.QueryFields.Values['kind'];
  var Address: string := if Kind = 'news' then 'https://www.example.com/news' else 'https://www.example.com/';
  Result := AClient.Get(Address).ContentAsString;
end;
```
