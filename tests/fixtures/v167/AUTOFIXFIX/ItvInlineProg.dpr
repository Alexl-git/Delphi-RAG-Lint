program ItvInlineProg;

{ v167 AUTOFIX-FIX harness: runs tests\autofix\declines\identical-then-else\inlinevar.pas.
  Expected output: in / released / after (the guard dies at the end of its block). }

{$APPTYPE CONSOLE}

uses
  inlinevar;

begin
  Run(False);
end.
