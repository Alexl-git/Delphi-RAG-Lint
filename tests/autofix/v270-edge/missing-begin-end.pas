unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

procedure One(A, B: Boolean);
begin
  if A then
    if B then
      Writeln('both')
    else
      Writeln('a only')
  else
    Writeln('none');
  for var I: Integer:= 1 to 2 do
    if B then
      Writeln('loop ', I);
end;

procedure Run;
begin
  One(True, True);
  One(True, False);
  One(False, True);
end;

end.
