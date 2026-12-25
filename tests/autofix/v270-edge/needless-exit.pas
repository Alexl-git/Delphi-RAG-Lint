unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

function Half(I: Integer): Integer;
begin
  Result:= I div 2;
  Exit(Result);
end;

procedure One(A: Boolean);
begin
  if A then
  begin
    Writeln('a');
    Exit;
  end
  else Writeln('b');
  Exit;
end;

procedure Run;
begin
  Writeln(Half(-3));
  One(True);
  One(False);
end;

end.
