unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

procedure One(A, B: Boolean; I: Integer);
begin
  if A then Exit
  else Writeln('first');
  if B then
    if I = 1 then Exit
    else Writeln('second');
  if I = 2 then
    Exit
  else
  begin
    Writeln('third');
    Writeln('fourth');
  end;
end;

procedure Run;
begin
  One(True, True, 1);
  One(False, True, 1);
  One(False, False, 2);
  One(False, True, 3);
end;

end.
