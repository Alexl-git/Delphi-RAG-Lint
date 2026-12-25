unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils, System.Variants, System.Math;

procedure One(A, B: Boolean; V: Variant);
begin
  if A then
    if B then
    else
      Writeln('not b')
  else
    Writeln('not a');
  if A and B then
  else
    Writeln('not both');
  if V then
  else
    Writeln('not v');
  if A then
    for var I: Integer:= 1 to 1 do
      if B then
      else
        Writeln('loop not b')
  else
    Writeln('outer else');
end;

procedure Above(D: Double; I: Integer);
begin
  if D > 1 then
  else Writeln('not above');
  if I > 1 then
  else Writeln('not above, whole');
  if (I = 0) and (D < 1) then
  else Writeln('both');
end;

procedure Run;
begin
  Above(NaN, 0);
  Above(2, 2);
  One(False, False, 0);
  One(True, False, 5);
  One(True, True, -1);
end;

end.
