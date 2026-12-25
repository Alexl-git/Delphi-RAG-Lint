unit uCookies;

interface

type
  TCookieJar = class
  public
    procedure AddServerCookie(const pText: string);
    procedure Receive(const pText: string);
  end;

  TReply = class
  public
    Cookies: TCookieJar;
    procedure Answer(const pText: string);
  end;

implementation

procedure TCookieJar.AddServerCookie(const pText: string);
begin
  Writeln(pText);
end;

procedure TCookieJar.Receive(const pText: string);
begin
  AddServerCookie(pText);
end;

procedure TReply.Answer(const pText: string);
begin
  Cookies.AddText(pText); // HIT
end;

end.
