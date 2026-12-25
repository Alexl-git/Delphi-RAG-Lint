unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

procedure One(A, B: Boolean; I: Integer; L: LongBool);
begin
  if not not A and B then Writeln('both');
  if not not (A or B) then Writeln('one');
  Writeln(not not I);
  if not not L then Writeln('long');
end;

procedure Run;
begin
  One(True, False, MaxInt, LongBool(2));
  One(True, True, -1, False);
end;

end.
