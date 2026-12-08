unit RcfUnit;

interface

procedure RunAll;

implementation

var
  GN: Integer;

function Outer: Integer;

  procedure Helper;
  var
    Result: Integer;
  begin
    Result := 1;
    GN := Result;
  end;

begin
  Helper;
  Outer := GN + 1;
end;

procedure RunAll;
begin
  GN := Outer;
end;

end.