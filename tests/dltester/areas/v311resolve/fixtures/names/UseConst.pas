unit UseConst;

interface

type
  TVarRec = record
    VType: Byte;
    VInteger: Integer;
  end;

procedure AddUp(const AValues: array of const);

implementation

procedure AddUp(const AValues: array of const);
var
  Total: Integer;
  I    : Integer;
begin
  Total:= 0;
  for I:= 0 to High(AValues) do
    with AValues[I] do
      if VType = 0 then Total:= Total + VInteger;
  if AValues[0].VType = 0 then System.Writeln(Total);
end;

end.
