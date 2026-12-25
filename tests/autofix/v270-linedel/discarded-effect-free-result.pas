unit Fixture;

interface

procedure Run;

implementation

function Pure(const S: string): Integer;
begin
  Result:= Length(S) + 1;
end;

procedure Work(const S: string);
begin
  Pure(S);
  Pure(S); Writeln('two on a line');
  Pure(S); // a note
  if S = '' then Pure(S);
  Writeln('after a single-line if');
  if S = '' then
    Pure(S);
  Writeln('after a two-line if');
  if S = '' then { why }
    Pure(S);
  Writeln('after a brace comment');
  if (S = '') or
     (S = 'x') then (* why *)
    Pure(S);
  Writeln('after a paren comment');
  case Length(S) of
    0: Pure(S);
    1:
      Pure(S);
    2: Writeln('two');
  end;
end;

procedure Run;
begin
  Work('ab');
end;

end.
