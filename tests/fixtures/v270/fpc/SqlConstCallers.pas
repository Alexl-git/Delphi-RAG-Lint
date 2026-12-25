unit SqlConstCallers;

{ Fixture for sql-injection-concat: a constant name and a parameter that every caller fills, together. A line marked FIRE must
  report whichever of the two exemptions the engine has: text from outside reaches it. A line marked MAY-DROP carries constant
  text only, so an engine that reads the callers may leave it out. }

interface

uses
  OtherUnit;

type
  THolder = class
  const
    cOfClass = ' AND A = 1';
  end;

function Run(const AUser: string): string;

implementation

{$J+}
const
  cTail = ' AND ACTIVE = 1';
  cWritten: string = '';
  SQL_WRITTEN: string = '';

function OnlyConst(const AWhere: string): string;
begin
  Result:= 'SELECT * FROM T WHERE A = 1' + AWhere;  // MAY-DROP: both callers pass a constant
end;

function OneOutside(const AWhere: string): string;
begin
  Result:= 'SELECT * FROM T WHERE A = 1' + AWhere;  // FIRE sql-injection-concat
end;

function ChainOutside(const AWhere: string): string;
begin
  Result:= 'SELECT * FROM T WHERE A = 1' + AWhere;  // FIRE sql-injection-concat
end;

function GetsWritten(const AWhere: string): string;
begin
  Result:= 'SELECT * FROM T WHERE A = 1' + AWhere;  // FIRE sql-injection-concat
end;

function GetsForeign(const AWhere: string): string;
begin
  Result:= 'SELECT * FROM T WHERE A = 1' + AWhere;  // FIRE sql-injection-concat
end;

function Elsewhere: string;
const
  gFilter = ' AND B = 2';
begin
  Result:= 'SELECT * FROM T WHERE A = 1' + gFilter;  // NEAR-MISS: a constant of this routine
end;

function Run(const AUser: string): string;
begin
  cWritten:= AUser;
  SQL_WRITTEN:= AUser;
  Result:= OnlyConst(cTail) + OnlyConst(cTail);
  Result:= Result + OneOutside(cTail) + OneOutside(AUser);
  Result:= Result + ChainOutside(cTail + AUser);
  Result:= Result + GetsWritten(cWritten);
  Result:= Result + GetsForeign(gFilter);
  Result:= 'SELECT * FROM T WHERE A = 1' + cWritten;  // FIRE sql-injection-concat
  Result:= 'SELECT * FROM T WHERE A = 1' + SQL_WRITTEN;  // FIRE sql-injection-concat
  Result:= 'SELECT * FROM T WHERE A = 1' + gFilter;  // FIRE sql-injection-concat
  Result:= 'SELECT * FROM T WHERE A = 1' + cOfClass;  // FIRE sql-injection-concat
  Result:= 'SELECT * FROM T WHERE A = 1' + cTail;  // NEAR-MISS: a constant of the unit
end;

end.