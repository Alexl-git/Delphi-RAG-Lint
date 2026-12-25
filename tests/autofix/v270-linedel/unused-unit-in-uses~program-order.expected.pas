unit Fixture;

interface

procedure Run;

implementation

uses
  HelpTwo,
  HelpOne
  ;

procedure Run;
begin
  Writeln(NameTwo);
end;

end.
