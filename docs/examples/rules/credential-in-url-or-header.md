---
rule: credential-in-url-or-header
units: System.SysUtils, System.Net.HttpClient
---

# credential-in-url-or-header

Everybody who has the program has the password: any viewer shows the texts in an exe. And a new password needs a new version.

## Wrong

```pascal
function LoadReport(AClient: THTTPClient): string;
begin
  Result := AClient.Get('https://reader:Winter2025@reports.intranet/today').ContentAsString;
end;
```

## Right

```pascal
function LoadReport(AClient: THTTPClient): string;
begin
  AClient.CustomHeaders['Authorization'] := 'Bearer ' + GetEnvironmentVariable('REPORT_TOKEN');
  Result := AClient.Get('https://reports.intranet/today').ContentAsString;
end;
```
