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
      1: begin Write('-'); Writeln('a  b'); end;
      2: begin Write('-'); Writeln('a b'); end;
      3: begin Write('-'); Writeln('c'); end;
      4: begin Write('-'); Writeln('c'); end;
    end;
end;

end.
