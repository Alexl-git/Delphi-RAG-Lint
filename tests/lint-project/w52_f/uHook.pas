unit uHook;

interface

type
  TNote = procedure(const S: string);

var
  OnNote : procedure(const S: string) = nil; // OK read-never-assigned
  OnSaved: procedure(const S: string) = nil;

procedure Say(const S: string);
procedure Save(const S: string);

implementation

procedure Say(const S: string);
begin
  if Assigned(OnNote) then OnNote(S);
end;

procedure Save(const S: string);
begin
  OnSaved(S);
end;

end.
