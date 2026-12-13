program ProjQ;

{ EXT169 COPY-PTR fixture project: defines PROJ_P, so COND-SEL copies lib\System.Classes.pas (a library root through
  the runner's registry fixture) into the project index; Spring.pas is the project's own unit. }

{$APPTYPE CONSOLE}

uses
  Spring in 'Spring.pas',
  PMain in 'PMain.pas';

begin
end.