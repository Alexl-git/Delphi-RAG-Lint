unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

procedure One(A, B, C: Integer; P, Q: Boolean);
begin
  Writeln(((A + B)) * C);
  Writeln((A) - ((B - C)));
  if ((P)) and ((Q or (A > 1))) then Writeln('yes');
  if not ((P and Q)) then Writeln('no');
end;

procedure Run;
begin
  One(1, 2, 3, True, False);
  One(5, 2, -3, True, True);
  One(0, 0, 0, False, True);
end;

end.
