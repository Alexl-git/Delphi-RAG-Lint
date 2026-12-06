program ProjQ;

{ 1.67 PTR167 fixture project: defines PROJ_P, so COND-SEL copies lib\System.Classes.pas (a library root through
  the runner's registry fixture) into the project index; Spring.pas and Twins.pas are the project's own units. }

{$APPTYPE CONSOLE}

uses
  Spring in 'Spring.pas',
  Twins in 'Twins.pas',
  PMain in 'PMain.pas';

begin
end.
