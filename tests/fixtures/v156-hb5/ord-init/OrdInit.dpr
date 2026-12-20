program OrdInit;

{ Fixture of DLTester twin DLT.T2l1.Hb, O4: Randomize is in the initialization section of uSeed, which runs
  before the program block that reaches the one Random -> YES (program-order). }

uses
  uSeed in 'uSeed.pas',
  uOrdGame in 'uOrdGame.pas';

begin
  RunGame;
end.
