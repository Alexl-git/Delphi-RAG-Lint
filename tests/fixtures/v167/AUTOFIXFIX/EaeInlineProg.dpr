program EaeInlineProg;

{ v167 AUTOFIX-FIX harness: runs tests\autofix\declines\else-after-exit\inlinevar.pas.
  Expected output: in / released / after (the guard dies at the end of the else block),
  then 1 / 2 / 0 (Count). }

{$APPTYPE CONSOLE}

uses
  inlinevar;

begin
  Run(False);
  Count(False);
end.
