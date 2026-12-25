unit Fixture;

interface

procedure Run;

implementation

uses
  HelpBase;

procedure Work(X: Integer; Grid: TBase);
var
  V: Integer;
begin
  V:= 0;
  if NextId > 0 then
    V:= 1
  else
    V:= 1;
  Writeln(V);
  if Grid[0] > 0 then
  begin
    Writeln('same');
  end
  else
  begin
    Writeln('same');
  end;
  if Grid.Cells[1] > 0 then V:= 2 else V:= 2;
  Writeln(V);
  if X > 0 then
    V:= 3
  else
    V:= 3;
  Writeln(V);
end;

procedure Run;
var
  Grid: TBase;
begin
  Grid:= TBase.Create;
  try
    Work(1, Grid);
  finally
    Grid.Free;
  end;
end;

end.
