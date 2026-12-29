unit uVarType;

interface

procedure ShowuVarType;

implementation

uses
  uK;  // HIT uses-global-census

procedure ShowuVarType;
var
  Thing: TThingOfK;
begin
  Thing := nil;
  Writeln(GStateOfK, K_TWO, Thing = nil);
end;

end.
