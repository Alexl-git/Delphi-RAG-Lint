unit Fixture;

{ The unit has a FreeAndNil of its own, which does something with nil too. }

interface

procedure Run;

implementation

type
  TThing = class
    Name: string;
  end;

procedure FreeAndNil(var A: TThing);
begin
  Writeln('own FreeAndNil, nil: ', A = nil);
  A.Free;
  A:= nil;
end;

procedure KeepOwnFreeAndNil(A: TThing);
begin
  if Assigned(A) then FreeAndNil(A);
end;

procedure Run;
begin
  KeepOwnFreeAndNil(nil);
  KeepOwnFreeAndNil(TThing.Create);
end;

end.