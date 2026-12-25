unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

procedure One(A: Boolean; I: Integer);
begin
  if A then
    case I of
      1: Writeln('one');
    end
  else
    Writeln('not a');
  case I of
    1: Writeln('one again');
  end;
end;

procedure Run;
begin
  One(False, 1);
  One(True, 1);
  One(True, 2);
end;

end.
