unit LoopIdx;

// Fixture for loop-index-exceeds-static-array (RC-D.1). A line that must report ends with "// FIRE <rule>".

interface

procedure Run;

implementation

const
  MAXN = 20;
  SMALL = 9;

var
  Ar: array[0..9] of Byte;
  Tbl: array[1..SMALL] of Integer;
  Dyn: array of Integer;

procedure Run;
var
  i, n: Integer;
begin
  for i := 0 to 999 do
    Ar[i] := $41; // FIRE loop-index-exceeds-static-array
  for i := 1 to MAXN do
  begin
    Tbl[i] := 0; // FIRE loop-index-exceeds-static-array
  end;
  for i := 0 to 12 do
    Tbl[i] := 1; // FIRE loop-index-exceeds-static-array
  for i := 0 to 9 do
    Ar[i] := 0;
  for i := 1 to SMALL do
    Tbl[i] := 0;
  for i := 0 to 999 do
    Ar[i mod 10] := 0;
  for i := 0 to 999 do
    Ar[i - 1] := 0;
  SetLength(Dyn, 1000);
  for i := 0 to 999 do
    Dyn[i] := 0;
  for i := 0 to n do
    Ar[i] := 0;
  for i := 0 to 999 do
    if i <= High(Ar) then
      Ar[i] := 0;
  for i := 0 to 999 do
    if Length(Ar) > i then
      Ar[i] := 0;
  for i := 0 to 999 do
  begin
    i := i + 1;
    Ar[i] := 0;
  end;
end;

end.
