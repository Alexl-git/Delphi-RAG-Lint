unit System;

interface

function Assigned(var P): Boolean;
procedure Renew(var P);

implementation

function Assigned(var P): Boolean;
begin
  Result:= Pointer(P) <> nil;
end;

procedure Renew(var P);
begin
  Pointer(P):= Pointer(1);
end;

end.
