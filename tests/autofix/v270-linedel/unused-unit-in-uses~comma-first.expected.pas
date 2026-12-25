unit Fixture;

interface

procedure Run;

implementation

uses
  HelpOne
  , HelpThree
  ;

procedure Run;
begin
  Writeln(NameOne, NameThree);
end;

end.
