---
rule: cookie-not-httponly
units: Web.HTTPApp
---

# cookie-not-httponly

Any script in the page can read the cookie. One foreign script is enough, and somebody else has the session of your user.

## Wrong

```pascal
procedure SendSession(AResponse: TWebResponse; const AId: string);
var
  Cookie: TCookie;
begin
  Cookie := AResponse.Cookies.Add;
  Cookie.Name := 'session';
  Cookie.Value := AId;
  Cookie.Secure := True;
  Cookie.HttpOnly := False;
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
