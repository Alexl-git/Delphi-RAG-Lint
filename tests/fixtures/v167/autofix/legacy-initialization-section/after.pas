unit RcfUnit;

{ legacy-initialization-section autofix: begin alone on its line, the block runs statements -> initialization }

interface

procedure RunAll;

implementation

var
  GCount: Integer;

procedure RunAll;
begin
  Writeln(GCount);
end;

initialization
  GCount := 42;
end.