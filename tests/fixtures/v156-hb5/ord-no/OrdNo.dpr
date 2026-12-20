program OrdNo;

{ Fixture of DLTester twin DLT.T2l1.Hb, O2: the twin of ord-yes with the two statements swapped -- the Random
  inside RunGame runs before the one Randomize -> NO (b-first, program-order). }

uses
  uOrdGame in 'uOrdGame.pas';

begin
  RunGame;
  Randomize;
end.
