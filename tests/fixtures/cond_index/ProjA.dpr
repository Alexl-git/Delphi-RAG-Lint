program ProjA;

{ COND-EXT fixture project: uses the lib\ units through the search path (no in-path), so a
  library section over lib\ owns them. }

{$APPTYPE CONSOLE}

uses
  LibUnit,
  LibUser,
  LibPlain;

var
  T: TLibThing;
begin
  T:= TLibThing.Create;
  try
    T.Foo;
  finally
    T.Free;
  end;
end.
