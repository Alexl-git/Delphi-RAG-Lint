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

procedure Check;
begin
  Prepare;
  OnlyInTests;
  OnlyTestValue(7);
  OnlyTestValue(7);
  OnlyTestValue(7);
end;

initialization
  Check;

end.