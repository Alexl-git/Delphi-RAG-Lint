unit Fixture;

interface

procedure Run;

implementation

uses
  HelpOne, HelpTwo,
  HelpThree, HelpFour;

procedure Run;
begin
  Writeln(NameOne, NameFour);
end;

end.
