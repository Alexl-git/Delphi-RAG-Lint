unit EmptyBlockComment;

interface

implementation

procedure Work;
begin
  { }
  Writeln('a');
  (* *)
  Writeln('b');
  { a real comment }
  Writeln('c');
end;

end.
