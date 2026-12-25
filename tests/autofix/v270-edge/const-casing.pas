unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

const
  max_rows = 5;
  defaultName = 'max_rows';

procedure Run;
var
  A: array[1..max_rows] of Integer;
begin
  Writeln(High(A), ' ', defaultName, ' ', max_rows / 2:0:2);
end;

end.
