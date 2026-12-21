program P2;

{ v220 COPYSEL2 fixture: PROJ_X copies CopyLib (a real difference); PROJ_Y copies nothing (DeclLib's
  PROJ_Y test changes no code). }

{$APPTYPE CONSOLE}

uses
  CopyLib,
  DeclLib;

var
  B: TCopyBase;
begin
  B:= TCopyBase.Create;
  B.Extra;
  B.Free;
end.
