unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

procedure One(N: Integer);
var
  S: string;
  I: Integer;
begin
  S:= 'a';
  for I:= 1 to N do S:= S + '.';
  for I:= 0 to N - 1 do S:= '-' + S;
  Writeln(S);
end;

procedure Run;
begin
  One(3);
  One(0);
  One(-5);
end;

end.
