---
rule: taint-html-output
units: Web.HTTPApp, System.NetEncoding, System.Classes, System.SysUtils
scope: project
---

# taint-html-output

The text of the request goes back to the browser as it is. A link with a script in it runs that script in the browser of whoever clicks on it.

## Wrong

```pascal
procedure ShowName(ARequest: TWebRequest; AResponse: TWebResponse);
begin
  var Name: string := ARequest.QueryFields.Values['name'];
  AResponse.Content := '<p>Hello ' + Name + '</p>';
end;
```

## Right

```pascal
procedure ShowName(ARequest: TWebRequest; AResponse: TWebResponse);
begin
  var Name: string := ARequest.QueryFields.Values['name'];
  AResponse.Content := '<p>Hello ' + TNetEncoding.HTML.Encode(Name) + '</p>';
end;
```

## Delphi 5

A variable declared inside the code came with Delphi 10.3. In older versions declare it in the var section of the routine.
