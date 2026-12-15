unit cookienothttponly;

// Fixture of rule cookie-not-httponly: a line ending in the FIRE marker comment must report, every other line must stay silent.

interface

implementation

procedure SetCookies(pResponse: TWebResponse; lCookie: TIdCookie; pForm: TForm);
begin
  lCookie.HttpOnly := False;  {FIRE}
  pResponse.Cookies[0].HttpOnly := False;  {FIRE}
  lCookie.HttpOnly := True;
  lCookie.Secure := False;
  pForm.HttpOnly := False;
end;
end.
