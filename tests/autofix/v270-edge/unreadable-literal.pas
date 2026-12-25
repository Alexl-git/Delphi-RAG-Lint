unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

procedure Run;
var
  D: Double;
begin
  D:= 1000000;
  Writeln(2147483647, ' ', 9223372036854775807, ' ', D:0:1, ' ', $FFFFFFFF, ' ', 1000000.5:0:1);
end;

end.
