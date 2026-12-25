unit Fixture;

interface

procedure Run;

implementation

uses
  {$IFDEF ALT} HelpThree, {$ELSE} {$ENDIF}
  HelpOne;

procedure Run;
begin
  Writeln(NameOne);
end;

end.
