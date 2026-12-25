unit Fixture;

interface

procedure Run;

implementation

{$IFNDEF ALT}
uses
  HelpOne;
{$ENDIF}

procedure Run;
begin
  Writeln('run');
end;

end.
