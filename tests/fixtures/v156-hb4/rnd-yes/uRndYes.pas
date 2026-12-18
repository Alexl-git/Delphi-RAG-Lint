unit uRndYes;

{ Fixture of DLTester DLT.T4fs18.V156Hb4, preset `randomize`: the one Random call runs after Randomize in the
  same routine -> YES. }

interface

function Roll: Integer;

implementation

function Roll: Integer;
begin
  Randomize;
  Result:= Random(6) + 1;
end;

end.
