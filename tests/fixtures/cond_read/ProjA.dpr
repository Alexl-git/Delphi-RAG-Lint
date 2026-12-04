program ProjA;

{ COND-READ fixture project: uses the lib\ units through the search path, so a library section over lib\ owns them. }

{$APPTYPE CONSOLE}

uses
  LibUnit,
  LibUser;

var
  T: TLibThing;
begin
  T:= TLibThing.Create;
  try
    T.Foo;
{$IFDEF PROJ_X}
    T.XOnly;
{$ENDIF}
  finally
    T.Free;
  end;
end.
