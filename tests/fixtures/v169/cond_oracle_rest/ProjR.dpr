program ProjR;

{ EXT169 COND-ORACLE-REST fixture project: defines PROJ_O, so COND-SEL copies lib\OLib.pas (a library root through the
  runner's registry fixture); lib\ODerived.pas stays library-only. }

{$APPTYPE CONSOLE}

uses
  RMain in 'RMain.pas';

begin
  Main;
end.