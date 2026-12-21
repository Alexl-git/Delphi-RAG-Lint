program XvProj;

{$APPTYPE CONSOLE}

uses
  XvUnit in 'XvUnit.pas',
  XvOut in '..\ext\XvOut.pas';

begin
  Writeln(RunXv + RunXvOut);
end.