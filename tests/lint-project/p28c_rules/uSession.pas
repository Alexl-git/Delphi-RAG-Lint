unit uSession;

interface

uses
  Web.HTTPApp;

procedure Start(pResponse: TWebResponse);

implementation

procedure Start(pResponse: TWebResponse);
var
  Cookie: TCookie;
begin
  Cookie := pResponse.Cookies.Add; // HIT
  Cookie.Name := 'session';
end;

end.
