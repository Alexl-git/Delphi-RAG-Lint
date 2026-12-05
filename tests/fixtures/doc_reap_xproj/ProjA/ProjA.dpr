program ProjA;

{ DOC-REAP-FIX fixture project A: defines PROJ_X (ProjA.dproj). }

{$APPTYPE CONSOLE}

uses
  SharedUnit in '..\shared\SharedUnit.pas',
  SharedPlain in '..\shared\SharedPlain.pas';

var
  S: TShared;
begin
  S:= TShared.Create;
  try
    S.Work;
    S.Mid;
    S.Gone;
    PlainWork;
{$IFDEF PROJ_X}
    S.XWork;
{$ENDIF}
  finally
    S.Free;
  end;
end.
