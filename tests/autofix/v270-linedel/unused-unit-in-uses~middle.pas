unit Fixture;

interface

procedure Run;

implementation

uses
  HelpOne,
  HelpTwo,
  HelpThree;

procedure Run;
begin
  Writeln(NameOne, NameThree);
end;

end.
