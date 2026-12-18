program P1;

{ v170 LIBSPEED fixture: the project that writes the seed. }

{$APPTYPE CONSOLE}

uses
  SeedLib;

var
  B: TSeedBase;
begin
  B:= TSeedBase.Create;
  B.Extra;
  B.Free;
end.