unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils, System.Math;

procedure One(V: Variant; B: Boolean; L: LongBool; I: Integer);
begin
  if V = True then Writeln('variant') else Writeln('no variant');
  if B = True then Writeln('boolean');
  if L = True then Writeln('longbool');
  if B = False then Writeln('not boolean');
  if (I > 0) <> False then Writeln('compare');
end;

procedure Above(D: Double);
begin
  if (D > 1) = False then Writeln('not above');
  if (D <= 1) <> True then Writeln('above');
  if (D > 1) = True then Writeln('greater');
end;

procedure Run;
begin
  Above(NaN);
  Above(2);
  One(5, True, LongBool(1), 1);
  One(0, False, LongBool(256), 0);
  One(-1, True, False, -1);
end;

end.
