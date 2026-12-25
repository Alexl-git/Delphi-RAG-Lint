unit Fixture;

interface

procedure Run;

implementation

const
  Dead = 1;
  Used = 2;
  {$IFDEF ALT}
  Alt1 = 3;
  {$ELSE}
  Dead2 = 4;
  {$ENDIF}
{$IFNDEF ALT}
const
  Dead3 = 5;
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
