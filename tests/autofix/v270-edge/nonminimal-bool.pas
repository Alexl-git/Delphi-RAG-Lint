unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils, System.Variants, System.Math;

function Total(A: Double): Double;
begin
  Result:= A * 2;
end;

procedure One(V: Variant; D: Double; const S: string; I: Integer);
begin
  if not (V = 1) then Writeln('variant differs');
  if not (V <> 1) then Writeln('variant same');
  if not (D = 1) then Writeln('double differs');
  if not (Total(D) <> 2) then Writeln('double same');
  if not (S = '') then Writeln('text');
  if not (I in [1, 2]) then Writeln('not in');
  if I not in [3] then Writeln('new operator');
end;

procedure Run;
begin
  NullEqualityRule:= ncrStrict;
  One(Null, NaN, '', 1);
  One(1, 1, 'x', 3);
  One(2, 0, 'x', 255);
end;

end.
