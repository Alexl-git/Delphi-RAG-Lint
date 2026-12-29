unit uConstType;

interface

procedure ShowuConstType;

implementation

uses
  uK;  // OK uses-global-census

procedure ShowuConstType;
var
  Thing: TThingOfK;
begin
  Thing := nil;
  Writeln(K_ONE, Thing = nil);
end;

end.
