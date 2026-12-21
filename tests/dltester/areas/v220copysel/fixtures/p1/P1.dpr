program P1;

{ v220 COPYSEL fixture: the project whose PROJ_X define copies CopyLib. }

{$APPTYPE CONSOLE}

uses
  CopyLib;

var
  B: TCopyBase;
begin
  B:= TCopyBase.Create;
  B.Extra;
  B.Free;
end.