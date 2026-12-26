unit uTestsB;

interface

uses
  DUnitX.TestFramework, uShapesB;

implementation

procedure Tries;
var
  LPart: TPart;
begin
  LPart:= TPart.Create;
  LPart.Run;
  LPart.Free;
end;

end.