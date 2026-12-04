library DprDeclaresRoutineLibrary;

procedure Exported; stdcall;  // MISS
begin
  Writeln('x');
end;

exports
  Exported;

begin
end.