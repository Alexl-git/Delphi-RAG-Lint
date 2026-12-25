unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

procedure One(A: PAnsiChar; W: PWideChar);
begin
  Writeln(Length(StrPas(A)));
  Writeln(Length(StrPas(W)));
end;

procedure Run;
var
  U: UTF8String;
begin
  U:= UTF8String('a'#$20AC'b');
  One(PAnsiChar(U), PWideChar('a'#$20AC'b'));
  One(nil, nil);
end;

end.
