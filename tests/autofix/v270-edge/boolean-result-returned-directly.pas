unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils, System.Variants, System.Math;

function Any(const V: Variant): Boolean;
begin
  if V then Result:= True else Result:= False;
end;

function Above(D: Double): Boolean;
begin
  if D > 1 then Result:= True else Result:= False;
end;

function NotAbove(D: Double): Boolean;
begin
  if D > 1 then Result:= False else Result:= True;
end;

procedure Run;
begin
  Writeln(Any(5), Any(0), Above(NaN), Above(2), Above(0), NotAbove(NaN), NotAbove(2));
end;

end.
