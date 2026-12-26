unit uResultTest;

{ An automated test. What it does with a function of the program says nothing about the program; its own routines are judged. }

interface

implementation

uses
  DUnitX.TestFramework, uResult, uValue;

function Prepare: Boolean; // HIT
begin
  Result := True;
end;

procedure Expect(ANumber: Integer; ALoudly: Boolean);
begin
  Writeln(ANumber, ALoudly);
end;

procedure Check;
begin
  Expect(1, True);
  Expect(2, True);
  Expect(3, True);
  Prepare;
  OnlyInTests;
  OnlyTestValue(7);
  OnlyTestValue(7);
  OnlyTestValue(7);
end;

initialization
  Check;

end.