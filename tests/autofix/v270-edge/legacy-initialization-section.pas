unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

var
  Count: Integer;

procedure Run;
begin
  Writeln(Count);
end;

begin
  Count:= 5;

end.
