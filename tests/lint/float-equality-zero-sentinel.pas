unit FloatEqZeroSentinel;

interface

implementation

procedure P(D, E: Double);
var
  B: Boolean;
begin
  B:= (D = 0) and (E <> 0.0);
  if D = 0.5 then
    WriteLn('a');
  if D = E then
    WriteLn('b');
  if 0 = D then
    WriteLn('c');
end;

end.