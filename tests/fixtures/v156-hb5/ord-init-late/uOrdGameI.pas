unit uOrdGameI;

{ Fixture of DLTester twin DLT.T2l1.Hb (program order): the one Random call of the program. }

interface

var
  GLast: Integer;

procedure RunGame;

implementation

procedure RunGame;
begin
  GLast:= Random(6);
end;

initialization
  RunGame;

end.
