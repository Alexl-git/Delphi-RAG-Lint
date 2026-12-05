program ProjB;

{ COND-DOC fixture project B: no extra define. Reads lib\LibUnit.pas from the library build and
  compiles shared\SharedUnit.pas without PROJ_X. }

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
  finally
    S.Free;
    T.Free;
  end;
end.
