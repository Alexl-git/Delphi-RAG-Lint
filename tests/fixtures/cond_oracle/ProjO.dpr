program ProjO;

{ COND-ORACLE fixture project: PROJ_X;PROJ_Q like cond_index\ProjA. The runner lays out
  <work>\cond_index\lib (the copied LibUnit, on the search path) and <work>\cond_oracle\lib2 (library only). }

{$APPTYPE CONSOLE}

uses
  ProjMain in 'ProjMain.pas';

begin
  Main;
end.