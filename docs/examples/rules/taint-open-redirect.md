---
rule: taint-open-redirect
units: Web.HTTPApp, System.SysUtils, System.Classes
scope: project
---

# taint-open-redirect

The target of the redirect comes from the request. A link to your site then leads to a copy of it on another site.

## Wrong

```pascal
procedure GoBack(ARequest: TWebRequest; AResponse: TWebResponse);
begin
  var Target: string := ARequest.QueryFields.Values['back'];
  AResponse.SendRedirect(Target);
end;
```

## Right

```pascal
procedure GoBack(ARequest: TWebRequest; AResponse: TWebResponse);
begin
  if ARequest.QueryFields.Values['back'] = 'orders' then
    AResponse.SendRedirect('/orders')
  else
    AResponse.SendRedirect('/');
end;
```
