---
rule: taint-path-traversal
units: Web.HTTPApp, System.SysUtils, System.Classes, System.IOUtils
scope: project
---

# taint-path-traversal

The name comes from the request. With "..\..\" in it the caller reads files outside the folder.

## Wrong

```pascal
function ReadReport(const AFolder: string; ARequest: TWebRequest): string;
begin
  var Name: string := ARequest.QueryFields.Values['name'];
  Result := TFile.ReadAllText(AFolder + '\' + Name, TEncoding.UTF8);
end;
```

## Right

```pascal
function ReadReport(const AFolder: string; ARequest: TWebRequest): string;
begin
  var Name: string := TPath.GetFileName(ARequest.QueryFields.Values['name']);
  Result := TFile.ReadAllText(AFolder + '\' + Name, TEncoding.UTF8);
end;
```
