unit Fixture;

interface

procedure Run;

implementation

uses
  HelpOne
  {$IFDEF ALT}
  , HelpThree
  {$ELSE}
  , HelpTwo
  {$ENDIF}
  ;

procedure Run;
begin
  Writeln(NameOne);
end;

end.
