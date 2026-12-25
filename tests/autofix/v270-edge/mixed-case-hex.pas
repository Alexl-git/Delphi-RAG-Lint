unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

procedure Run;
begin
  Writeln($ffFF, ' ', $7fffFFFF, ' ', $aBcDeF0123);
end;

end.
