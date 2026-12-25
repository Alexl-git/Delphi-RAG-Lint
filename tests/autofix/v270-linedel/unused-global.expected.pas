unit Fixture;

interface

procedure Run;

implementation

const
  Keep1 = 2;
  Dead2 = 3; Keep2 = 4;
  Dead3 = 5; // a note
  Keep3 = 6;


const Dead4 = 7; Keep4 = 8;

procedure Run;
begin
  Writeln(Keep1 + Keep2 + Keep3 + Keep4);
end;

end.
