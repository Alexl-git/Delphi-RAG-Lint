unit Fixture;

interface

procedure Run;

implementation

uses
  HelpOne, // a note
  HelpTwo;

procedure Run;
begin
  Writeln(NameTwo);
end;

end.
