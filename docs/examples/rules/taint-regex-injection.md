---
rule: taint-regex-injection
units: Web.HTTPApp, System.RegularExpressions, System.SysUtils, System.Classes
scope: project
---

# taint-regex-injection

The caller writes the pattern. Some patterns keep the program busy for hours on a short text.

## Wrong

```pascal
function HasWord(const AText: string; ARequest: TWebRequest): Boolean;
begin
  var Word: string := ARequest.QueryFields.Values['word'];
  Result := TRegEx.IsMatch(AText, Word);
end;
```

## Right

```pascal
function HasWord(const AText: string; ARequest: TWebRequest): Boolean;
begin
  var Word: string := ARequest.QueryFields.Values['word'];
  Result := TRegEx.IsMatch(AText, TRegEx.Escape(Word));
end;
```
