program ProjB;

{ DOC-REAP-FIX fixture project B: no extra define. }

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
{$IFNDEF PROJ_X}
    S.YWork;
{$ENDIF}
  finally
    S.Free;
  end;
end.
