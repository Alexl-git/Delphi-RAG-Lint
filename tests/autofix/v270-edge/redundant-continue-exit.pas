unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

procedure One(A: Boolean);
begin
  for var I: Integer:= 1 to 2 do
  begin
    Writeln(I);
    if A then
    begin
      Writeln('a');
      Continue;
    end;
    Continue;
  end;
  try
    Writeln('try');
    Exit;
  finally
    Writeln('finally');
  end;
end;

procedure Run;
begin
  One(True);
  One(False);
end;

end.
