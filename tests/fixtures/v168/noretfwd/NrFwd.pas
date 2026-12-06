unit NrFwd;

interface

procedure Fail1(Code: Integer); noreturn;
procedure Run(X: Integer);

implementation

procedure Fail2(Code: Integer); forward;

procedure Run(X: Integer);
begin
  if X < 0 then
    Fail2(X);
  if X > 100 then
    Fail1(X);
end;

procedure Fail1(Code: Integer);
begin
  raise TObject.Create;
end;

procedure Fail2(Code: Integer); noreturn;
begin
  raise TObject.Create;
end;

end.
