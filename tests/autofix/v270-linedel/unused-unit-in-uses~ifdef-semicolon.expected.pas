unit Fixture;

interface

procedure Run;

implementation

uses
  HelpOne
  {$IFDEF ALT} , HelpTwo; {$ELSE} ; {$ENDIF}

procedure Run;
begin
  Writeln('run');
end;

end.
