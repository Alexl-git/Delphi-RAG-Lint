unit uPairs;

interface

type
  TPair = array[0..1] of string;

procedure Show(const ALines: array of string);

implementation

const
  NAMES: array[0..1] of array[0..1] of string = (('a', 'b'), ('c', 'd'));
  GRID: array[0..1, 0..1] of string = (('a', 'b'), ('c', 'd'));

var
  Pairs: array[0..1] of TPair;
  Lists: array[0..1] of array of string;

procedure Show(const ALines: array of string);
begin
  for var I := 0 to High(NAMES) do // OK index-loop-to-for-in
    Writeln(NAMES[I][0]);
  for var I := 0 to High(GRID) do // OK index-loop-to-for-in
    Writeln(GRID[I][0]);
  for var I := 0 to High(Pairs) do // OK index-loop-to-for-in
    Writeln(Pairs[I][0]);
  for var I := 0 to High(Lists) do // HIT index-loop-to-for-in
    Writeln(Lists[I][0]);
  for var I := 0 to High(ALines) do // HIT index-loop-to-for-in
    Writeln(ALines[I]);
end;

end.
