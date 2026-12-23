unit RepeatedElseIfFp24;

interface

implementation

procedure Classify(C: Char; var R: Integer);
begin
  if C in ['A'..'Z'] then R := 1
  else if C in ['a'..'z'] then R := 2
  else R := 0;
end;

procedure Same(C: Char; var R: Integer);
begin
  if C in ['A'..'Z'] then R := 1
  else if C in ['A'..'Z'] then R := 2
  else R := 0;
end;

procedure SameIdent(Ch: Char; var R: Integer);
begin
  if Ch = 'x' then R := 1
  else if CH = 'x' then R := 2;
end;

end.
