unit Fixture;

interface

procedure Run;

implementation

uses
  {$IFDEF ALT} HelpThree, {$ELSE} HelpTwo, {$ENDIF}
  HelpOne;

procedure Run;
begin
  Writeln(NameOne);
end;

end.
