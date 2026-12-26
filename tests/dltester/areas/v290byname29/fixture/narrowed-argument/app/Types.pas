unit Types;

interface

type
  TTotal = Int64;

procedure Reserve(pBytes: Integer);

implementation

procedure Reserve(pBytes: Integer);
begin
  Writeln(pBytes);
end;

end.
