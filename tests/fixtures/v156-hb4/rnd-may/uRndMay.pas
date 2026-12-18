unit uRndMay;

{ Fixture of DLTester DLT.T4fs18.V156Hb4, preset `randomize`: Randomize sits in one exported routine, Random in
  another; nothing in the index orders the two -> MAY. }

interface

procedure Seed;
function Roll: Integer;

implementation

procedure Seed;
begin
  Randomize;
end;

function Roll: Integer;
begin
  Result:= Random(6) + 1;
end;

end.
