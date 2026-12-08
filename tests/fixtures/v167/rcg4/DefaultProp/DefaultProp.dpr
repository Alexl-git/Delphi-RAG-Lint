program DefaultProp;

{ 1.67 RC-G4 fixture (PLAN-RULES-167 G4.2 explicit-default-property-reference). The runner indexes a COPY of this
  folder into a scratch DB and lints uDefaultProp.pas; `// FIRE` marks every line that must report. }

{$APPTYPE CONSOLE}

uses
  uDefaultProp in 'uDefaultProp.pas';

begin
end.
