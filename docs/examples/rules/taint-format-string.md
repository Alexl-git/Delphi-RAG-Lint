---
rule: taint-format-string
units: Web.HTTPApp, System.SysUtils, System.Classes
scope: project
---

# taint-format-string

The caller writes the format text. A "%d" in it raises an exception, because the value is a string.

## Wrong

```pascal
function Greeting(const AName: string; ARequest: TWebRequest): string;
begin
  var Pattern: string := ARequest.QueryFields.Values['text'];
  Result := Format(Pattern, [AName]);
end;
```

## Right

```pascal
function Greeting(const AName: string; ARequest: TWebRequest): string;
begin
  var Welcome: string := ARequest.QueryFields.Values['text'];
  Result := Format('%s %s', [Welcome, AName]);
end;
```
