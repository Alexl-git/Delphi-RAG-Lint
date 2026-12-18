unit NoSpr;

interface

var
  GRaw: Int64;

implementation

procedure Setup;
begin
  PInt64(@GRaw)^ := 1;
end;

initialization
  Setup;

end.
