program RxProj;

{$APPTYPE CONSOLE}

uses
  RxAnc in 'RxAnc.pas',
  RxHelp in 'RxHelp.pas',
  RxBack in 'RxBack.pas',
  RxCyc in 'RxCyc.pas',
  RxTarget in 'RxTarget.pas',
  RxUnit in 'RxUnit.pas',
  RxUnit2 in 'RxUnit2.pas';

begin
  Writeln(RunRx + RunTarget);
end.
