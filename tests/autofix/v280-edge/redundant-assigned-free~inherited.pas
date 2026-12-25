unit Fixture;

{ The Free comes from the parent of the helper in scope, declared in a unit this one does not use. }

interface

procedure Run;

implementation

uses
  Helper1;

procedure KeepInheritedHelper(A: TThing);
begin
  if Assigned(A) then A.Free;
end;

procedure Run;
begin
  KeepInheritedHelper(nil);
end;

end.