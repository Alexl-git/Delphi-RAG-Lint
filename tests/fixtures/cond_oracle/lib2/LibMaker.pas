unit LibMaker;

{ COND-ORACLE fixture: a LIBRARY unit (never copied) whose routine and global are typed by the copied
  TLibThing, so `MakeThing.Foo` / `GThing.Foo` reach the copy through a library declaration. }

interface

uses
  LibUnit;

function MakeThing: TLibThing;

var
  GThing: TLibThing;

implementation

function MakeThing: TLibThing;
begin
  Result:= nil;
end;

end.