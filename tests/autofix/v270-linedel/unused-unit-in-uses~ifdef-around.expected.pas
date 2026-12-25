unit Fixture;

interface

procedure Run;

implementation

{$IFNDEF ALT}
{$ENDIF}

procedure Run;
begin
  Writeln('run');
end;

end.
