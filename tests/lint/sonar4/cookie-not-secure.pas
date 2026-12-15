unit cookienotsecure;

// Fixture of rule cookie-not-secure: a line ending in the FIRE marker comment must report, every other line must stay silent.

interface

implementation

procedure SetCookies(pResponse: TWebResponse; lCookie: TCookie; pConn: TIdTCPClient);
begin
  lCookie.Secure := False;  {FIRE}
  pResponse.Cookies[0].Secure := False;  {FIRE}
  lCookie.Secure := True;
  lCookie.HttpOnly := False;
  pConn.Secure := False;
end;
end.
