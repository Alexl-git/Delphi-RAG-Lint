program ProjH;

{ COPYBIND-167 fixture project, the control: the two container units are listed WITH an in-path, so
  they are this project's own units (never a COND-SEL copy) -- a TList the project declares itself. }

{$APPTYPE CONSOLE}

uses
  System.Classes in 'lib\System.Classes.pas',
  System.Generics.Collections in 'lib\System.Generics.Collections.pas',
  GUtil in 'GUtil.pas',
  GMain in 'GMain.pas';

begin
end.