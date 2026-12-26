unit Fixture;

{ The unit has an Assigned of its own, which says more than "not nil". }

interface

procedure Run;

implementation

type
  TThing = class
    Mine: Boolean;
    destructor Destroy; override;
  end;

destructor TThing.Destroy;
begin
  Writeln('gone');
  inherited;
end;

function Assigned(A: TThing): Boolean;
begin
  Result:= (A <> nil) and A.Mine;
end;

procedure KeepOwnAssigned(A: TThing);
begin
  if Assigned(A) then A.Free;
end;

procedure Run;
begin
  KeepOwnAssigned(TThing.Create);
end;

end.