program P3;

{ v170 LIBSPEED fixture: a project that declares a type of the library units a copy reaches (TSeedOther). }

{$APPTYPE CONSOLE}

uses
  SeedLib;

type
  TSeedOther = class
  public
    function Twist(A: Integer): Integer;
  end;

function TSeedOther.Twist(A: Integer): Integer;
begin
  Result:= A;
end;

var
  O: TSeedOther;
begin
  O:= TSeedOther.Create;
  O.Twist(1);
end.