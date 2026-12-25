unit Fixture;

interface

procedure Run;

implementation

uses
  HelpBase;

function Twice(pValue: Integer): Integer;
begin
  Result:= pValue * 2;
end;

procedure Work(X: Integer; Grid: TBase);
begin
  Twice(X);
  Twice(NextId);
  Twice(NextId());
  Twice(Grid.Cells[0]);
  Twice(Grid[1]);
  Twice(3 + X);
  Writeln(Twice(X));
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
