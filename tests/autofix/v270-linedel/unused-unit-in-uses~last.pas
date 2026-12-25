unit Fixture;

interface

procedure Run;

implementation

uses
  HelpOne,
  HelpTwo;

procedure Run;
begin
  Writeln(NameOne);
end;

end.
