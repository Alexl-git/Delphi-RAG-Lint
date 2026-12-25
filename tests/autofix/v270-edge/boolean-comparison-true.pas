unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

procedure One(V: Variant; B: Boolean; L: LongBool; I: Integer);
begin
  if V = True then Writeln('variant') else Writeln('no variant');
  if B = True then Writeln('boolean');
  if L = True then Writeln('longbool');
  if B = False then Writeln('not boolean');
  if (I > 0) <> False then Writeln('compare');
end;

procedure Run;
begin
  One(5, True, LongBool(1), 1);
  One(0, False, LongBool(256), 0);
  One(-1, True, False, -1);
end;

end.
