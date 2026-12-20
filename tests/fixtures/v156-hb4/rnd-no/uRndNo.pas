unit uRndNo;

{ Fixture of DLTester twin DLT.T2l1.Hb, preset `randomize`: Random is called, Randomize never -> NO. }

interface

function Roll: Integer;

implementation

function Roll: Integer;
begin
  Result:= Random(6) + 1;
end;

end.
