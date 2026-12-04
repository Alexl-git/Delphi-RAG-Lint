unit LoopVarTooNarrow;

// Fixture for rule loop-var-too-narrow.

interface

uses
  System.Classes;

implementation

procedure Run(List: TStringList; const S: string; Dyn: TBytes);
var
  i: Integer;
  b: Byte;
  w: Word;
  Arr: array[0..9] of Integer;
begin
  for b := 0 to List.Count - 1 do
    Inc(i);
  for w := Length(S) downto 1 do
    Inc(i);
  for b := 0 to High(Dyn) do
    Inc(i);
  for i := 0 to List.Count - 1 do
    Inc(w);
  for b := 0 to 15 do
    Inc(i);
  for b := 0 to High(Arr) do
    Inc(i);
  for w := High(Arr) downto 0 do
    Inc(i);
end;

end.
