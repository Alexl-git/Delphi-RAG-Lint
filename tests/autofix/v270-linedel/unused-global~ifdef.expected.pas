unit Fixture;

interface

procedure Run;

implementation

const
  Used = 2;
  {$IFDEF ALT}
  Alt1 = 3;
  {$ELSE}
  {$ENDIF}
{$IFNDEF ALT}
{$ENDIF}
const
  {$IFNDEF ALT}
  Dead4 = 6;
  {$ELSE}
  Alt2 = 7;
  {$ENDIF}

procedure Run;
begin
  {$IFDEF ALT}
  Writeln(Used + Alt1 + Alt2);
  {$ELSE}
  Writeln('none');
  {$ENDIF}
end;

end.
