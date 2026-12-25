unit uNarrowLoop;

interface

type
  TShade = (shLight, shDark);
procedure Walk(const pRow: array of Integer; const pList: TArray<Integer>);

implementation

procedure Walk(const pRow: array of Integer; const pList: TArray<Integer>);
var
  I: Byte;
  Fixed: array[0..9] of Integer;
begin
  for I := 0 to High(pRow) do // HIT
    Writeln(pRow[I]);
  for I := 0 to High(pList) do // HIT
    Writeln(pList[I]);
  for I := 0 to High(Fixed) do
    Fixed[I] := I;
  for I := 0 to Ord(High(TShade)) do
    Writeln(I);
end;

end.
