unit Fixture;

interface

procedure Run;

implementation

uses
  HelpOne // one
  , HelpTwo
  ;

procedure Run;
begin
  Writeln(NameOne);
end;

end.
