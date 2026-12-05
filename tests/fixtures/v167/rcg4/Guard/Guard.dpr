program Guard;

{ 1.67 RC-G4 fixture (PLAN-RULES-167 G4.3 unused-guard-interface). The runner indexes a COPY of this folder into a
  scratch DB and lints uUse.pas; `// FIRE` marks every line that must report. }

{$APPTYPE CONSOLE}

uses
  uGuard in 'uGuard.pas',
  uUse in 'uUse.pas';

begin
end.
