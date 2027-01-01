unit Fixture;

interface

procedure Run;

implementation

{ values out of order: a list of numbers one after the other is kept whole (2.18) }

const
  Keep1 = 20;
  Dead2 = 3; Keep2 = 40;
  Dead3 = 5; // a note
  Keep3 = 60;


const Dead4 = 7; Keep4 = 80;

procedure Run;
begin
  Writeln(Keep1 + Keep2 + Keep3 + Keep4);
end;

end.
