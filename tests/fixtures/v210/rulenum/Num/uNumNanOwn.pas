unit uNumNanOwn;

interface

implementation

type
  TState = (Idle, Nan);

procedure Own(S: TState);
begin
  if S = Nan then Exit;         { an enum value of this unit }
end;

end.