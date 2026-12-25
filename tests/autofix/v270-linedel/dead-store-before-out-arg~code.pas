unit Fixture;

interface

procedure Run;

implementation

uses
  HelpBase;

function Fetch(out pValue: Integer): Boolean;
begin
  pValue:= 7;
  Result:= True;
end;

procedure Work(X: Integer; Grid: TBase);
var
  V: Integer;
begin
  V:= NextId;
  if Fetch(V) then Writeln(V);
  V:= Grid[0];
  if Fetch(V) then Writeln(V);
  V:= X;
  if Fetch(V) then Writeln(V);
  V:= 0;
  if Fetch(V) then Writeln(V);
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
