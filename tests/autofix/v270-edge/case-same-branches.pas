unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

procedure Run;
var
  I: Integer;
begin
  for I:= 1 to 5 do
    case I of
      1: Writeln('a  b');
      2: Writeln('a b');
      3: Writeln('c');
      4: Writeln('c');
    end;
end;

end.
