unit Fixture;

interface

procedure Run;

implementation

uses
  HelpBase;

type
  TBox = class
    Size: Integer;
  end;

procedure Work(X: Integer; Grid: TBase; Box: TBox);
var
  V: Integer;
  G: IGate;
  M: TMoney;
  S: string;
  B: TBox;
begin
  V:= X + 1;
  V:= 0;
  Writeln(V);
  V:= NextId;
  V:= 1;
  Writeln(V);
  V:= Grid.Cells[0];
  V:= 2;
  Writeln(V);
  V:= Grid[0];
  V:= 3;
  Writeln(V);
  V:= Box.Size;
  V:= 4;
  Writeln(V);
  S:= 'a';
  S:= 'b';
  Writeln(S);
  M:= 5;
  M:= 6;
  Writeln(M.Value);
  B:= nil;
  B:= Box;
  Writeln(B.Size);
  G:= TGate.Create;
  G:= nil;
  Writeln('gate is nil');
  G:= TGate.Create;
  if G = nil then
    Writeln('never');
  G:= nil;
  G:= TGate.Create;
  if G <> nil then
    Writeln('end');
end;

procedure Run;
var
  Grid: TBase;
  Box: TBox;
begin
  Grid:= TBase.Create;
  Box:= TBox.Create;
  try
    Work(1, Grid, Box);
  finally
    Box.Free;
    Grid.Free;
  end;
end;

end.
