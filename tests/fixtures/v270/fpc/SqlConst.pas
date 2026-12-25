unit SqlConst;

{ Fixture for sql-injection-concat: the spliced name is a constant of this file, whatever its spelling. A line marked FIRE
  must report; a line marked NEAR-MISS must not. }

interface

function Query(const AFilter: string): string;

implementation

const
  cActive = 'ACTIVE = 1';

function Query(const AFilter: string): string;
const
  CRecent = 'AGE < 30';
var
  LFilter: string;
begin
  LFilter:= AFilter;
  Result:= 'SELECT * FROM T WHERE A = 1 AND ' + CRecent;  // NEAR-MISS: a constant of the routine
  Result:= 'SELECT * FROM T WHERE A = 1 AND ' + cActive + ' AND ' + CRecent;  // NEAR-MISS: two constants
  Result:= 'SELECT * FROM T WHERE A = 1 AND ' + LFilter;  // FIRE sql-injection-concat
  Result:= 'SELECT * FROM T WHERE A = 1 AND ' + CRecent + AFilter;  // FIRE sql-injection-concat
end;

end.
