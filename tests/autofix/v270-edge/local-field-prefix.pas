unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

procedure One(I: Integer);
var
  FTotal: Integer;
begin
  FTotal:= I;
  Inc(FTotal);
  Writeln('FTotal ', FTotal);
end;

procedure Run;
begin
  One(0);
  One(-1);
end;

end.
