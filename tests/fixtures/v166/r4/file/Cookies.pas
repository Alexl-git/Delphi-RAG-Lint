unit Cookies;

{ Fixture v166 R4 (rule cookie-without-secure): a routine that adds a cookie and never mentions Secure /
  HttpOnly reports; one that sets both does not. }

interface

procedure NoFlags(AResponse: TWebResponse);
procedure SecureOnly(AResponse: TWebResponse);
procedure Both(AResponse: TWebResponse);
procedure IndyCookie(AInfo: TIdHTTPResponseInfo);
procedure NoCookie(AResponse: TWebResponse);

implementation

procedure NoFlags(AResponse: TWebResponse);
var
  LCookie: TCookie;
begin
  LCookie := AResponse.Cookies.Add;  // FIRE cookie-without-secure
  LCookie.Name := 'sid';
  LCookie.Value := NewSession;
end;

procedure SecureOnly(AResponse: TWebResponse);
var
  LCookie: TCookie;
begin
  LCookie := AResponse.Cookies.Add;  // FIRE cookie-without-secure
  LCookie.Name := 'sid';
  LCookie.Secure := True;
end;

procedure Both(AResponse: TWebResponse);
var
  LCookie: TCookie;
begin
  LCookie := AResponse.Cookies.Add;
  LCookie.Name := 'sid';
  LCookie.Secure := True;
  LCookie.HttpOnly := True;
end;

procedure IndyCookie(AInfo: TIdHTTPResponseInfo);
var
  LCookie: TIdCookie;
begin
  LCookie := TIdCookie.Create(nil);  // FIRE cookie-without-secure
  LCookie.CookieName := 'sid';
  AInfo.Cookies.AddCookie(LCookie);
end;

procedure NoCookie(AResponse: TWebResponse);
begin
  AResponse.Content := 'hello';
end;

end.