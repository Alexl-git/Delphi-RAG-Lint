unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

procedure One(A: Boolean);
begin
  Writeln('one'); Writeln('two; three'); // note
  if A then Writeln('a'); Writeln('always');
  for var I: Integer:= 1 to 2 do Writeln(I); Writeln('end');
end;

procedure Run;
begin
  One(True); One(False);
end;

end.
