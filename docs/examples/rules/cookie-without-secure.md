---
rule: cookie-without-secure
units: Web.HTTPApp
---

# cookie-without-secure

Both protections are off until you switch them on. Without them the cookie travels over plain HTTP, and every script in the page can read it.

## Wrong

```pascal
procedure SendSession(AResponse: TWebResponse; const AId: string);
var
  Cookie: TCookie;
begin
  Cookie := AResponse.Cookies.Add;
  Cookie.Name := 'session';
  Cookie.Value := AId;
end;
```

## Right

```pascal
procedure SendSession(AResponse: TWebResponse; const AId: string);
var
  Cookie: TCookie;
begin
  Cookie := AResponse.Cookies.Add;
  Cookie.Name := 'session';
  Cookie.Value := AId;
  Cookie.Secure := True;
  Cookie.HttpOnly := True;
end;
```
