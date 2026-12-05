program ProjA;

{ COND-DOC fixture project A: defines PROJ_X (ProjA.dproj). Holds lib\LibUnit.pas as a conditional
  copy and compiles shared\SharedUnit.pas with PROJ_X. }

{$APPTYPE CONSOLE}

uses
  SharedUnit in '..\shared\SharedUnit.pas',
  SharedPlain in '..\shared\SharedPlain.pas',
  LibUnit;

var
  T: TLibThing;
  S: TShared;
begin
  T:= TLibThing.Create;
  S:= TShared.Create;
  try
    T.Foo;
    S.Work;
    PlainWork;
{$IFDEF PROJ_X}
    T.XOnly;
    S.XWork;
{$ENDIF}
  finally
    S.Free;
    T.Free;
  end;
end.
