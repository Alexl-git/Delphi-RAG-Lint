---
rule: cookie-not-secure
units: Web.HTTPApp
---

# cookie-not-secure

The browser also sends this cookie over plain HTTP. Whoever listens in the same wireless network has the session.

## Wrong

```pascal
procedure SendSession(AResponse: TWebResponse; const AId: string);
var
  Cookie: TCookie;
begin
  Cookie := AResponse.Cookies.Add;
  Cookie.Name := 'session';
  Cookie.Value := AId;
  Cookie.HttpOnly := True;
  Cookie.Secure := False;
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
  Cookie.HttpOnly := True;
  Cookie.Secure := True;
end;
```
