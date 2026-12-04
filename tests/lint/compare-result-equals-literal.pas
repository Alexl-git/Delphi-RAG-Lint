unit CompareResultEqualsLiteral;

// Fixture for rule compare-result-equals-literal.
// Hits: the CompareStr family result compared with 1 or -1 (the RTL returns any sign value, not just -1/0/1).
// Silent: > 0 / < 0 forms, comparison with 0, AnsiCompareStr (not listed), CompareValue (exactly -1/0/1).

interface

implementation

uses
  System.SysUtils, System.Math;

procedure Run(const A, B: string; X, Y: Integer);
begin
  if CompareStr(A, B) = 1 then Exit;
  if CompareText(A, B) <> -1 then Exit;
  if StrComp(PChar(A), PChar(B)) = -1 then Exit;
  if 1 = CompareStr(A, B) then Exit;
  if CompareStr(A, B) > 0 then Exit;
  if CompareStr(A, B) = 0 then Exit;
  if AnsiCompareStr(A, B) = 1 then Exit;
  if CompareValue(X, Y) = -1 then Exit;
end;

end.