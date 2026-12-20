program OrdMay;

{ Fixture of DLTester twin DLT.T2l1.Hb, O3: the twin of ord-yes with Randomize under a condition -> MAY. }

uses
  uOrdGame in 'uOrdGame.pas';

begin
  if ParamCount > 0 then Randomize;
  RunGame;
end.
