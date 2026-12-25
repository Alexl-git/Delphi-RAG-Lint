unit Fixture;

interface

procedure Run;

implementation

uses
  HelpBase;

procedure Work(X: Integer; Grid: TBase);
var
  A: Integer;
  B: Integer;
  C: Integer;
  M: TMoney;
begin
  A:= NextId;
  B:= Grid[0];
  C:= X + 1;
  M:= 5;
  Writeln('work');
end;

procedure Gate;
var
  G: IGate;
begin
  G:= TGate.Create;
  Writeln('the gate is open');
end;

procedure Run;
var
  Grid: TBase;
begin
  Grid:= TBase.Create;
  try
    Work(1, Grid);
    Gate;
  finally
    Grid.Free;
  end;
end;

end.
