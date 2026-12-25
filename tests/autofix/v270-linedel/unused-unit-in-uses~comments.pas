unit Fixture;

interface

procedure Run;

implementation

uses
  HelpOne, // one
  HelpTwo, { two }
  HelpThree; // three

procedure Run;
begin
  Writeln(NameOne);
end;

end.
