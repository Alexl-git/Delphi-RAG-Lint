unit LibUser;

{ COND-EXT fixture: a library unit that only USES LibUnit (never copied itself, spec question 3). }

interface

uses
  LibUnit;

procedure UseThing;

implementation

procedure UseThing;
var
  T: TLibThing;
begin
  T:= TLibThing.Create;
  try
    T.Foo;
  finally
    T.Free;
  end;
end;

end.
