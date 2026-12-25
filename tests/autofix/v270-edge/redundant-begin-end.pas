unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

procedure One(A, B: Boolean);
begin
  if A then
  begin
    for var I: Integer:= 1 to 1 do if B then Writeln('both');
  end

  else
    Writeln('not a');
  if A then
  begin
    Writeln('a')
  end
  { a note }
  else
    Writeln('not a again');
end;

procedure Run;
begin
  One(False, False);
  One(True, False);
  One(True, True);
end;

end.
