unit RcfUnit;

{ legacy-initialization-section autofix DECLINES: begin shares its line with code }

interface

procedure RunAll;

implementation

var
  GCount: Integer;

procedure RunAll;
begin
  Writeln(GCount);
end;

begin GCount := 42;
end.