unit LibUser;

{ COND-READ fixture: a library unit that only USES LibUnit (never copied; its call stays a library answer). }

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
