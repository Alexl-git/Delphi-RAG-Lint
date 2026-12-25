unit Fixture;

{ The unit has an Assigned of its own. }

interface

procedure Run;

implementation

type
  TThing = class
    Ready: Boolean;
  end;

function Assigned(A: TThing): Boolean;
begin
  Result:= (A <> nil) and A.Ready;
end;

procedure KeepOwnAssigned(A: TThing);
begin
  if A <> nil then Writeln('there') else Writeln('not there');
end;

procedure Run;
begin
  KeepOwnAssigned(nil);
  KeepOwnAssigned(TThing.Create);
  Writeln(Assigned(nil));
end;

end.