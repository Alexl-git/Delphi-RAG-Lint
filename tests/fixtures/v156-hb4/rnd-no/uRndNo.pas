unit uRndNo;

{ Fixture of DLTester DLT.T4fs18.V156Hb4, preset `randomize`: Random is called, Randomize never -> NO. }

interface

function Roll: Integer;

implementation

function Roll: Integer;
begin
  Result:= Random(6) + 1;
end;

end.
