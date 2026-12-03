unit ShiftCountOutOfRange;

// Fixture for rule shift-count-out-of-range.
// Hits: 32-bit identifier shifted by >= 32, 64-bit identifier by >= 64, small literal shifted by >= 32.
// Silent: Int64 cast operand, Int64 variable shifted by 40, non-literal count, in-range counts.

interface

implementation

procedure Run;
var
  V: Integer;
  I64: Int64;
  N: Integer;
  R: Int64;
begin
  R := V shl 32;
  R := 1 shl 40;
  R := V shr 33;
  R := I64 shl 64;
  R := Int64(1) shl 40;
  R := I64 shl 40;
  R := V shl N;
  R := V shl 31;
  R := 1 shl 5;
end;

end.
