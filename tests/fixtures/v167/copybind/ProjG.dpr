program ProjG;

{ COPYBIND-167 fixture project: defines PROJ_G, so COND-SEL copies lib\System.Generics.Collections.pas
  (a library root through the runner's registry fixture) into the project index. }

{$APPTYPE CONSOLE}

uses
  GUtil in 'GUtil.pas',
  GMain in 'GMain.pas',
  GInit in 'GInit.pas',
  GInit2 in 'GInit2.pas';

begin
end.