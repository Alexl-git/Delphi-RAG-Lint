unit uUnique;

{ v169 SONAR-3 fixture: no clone of anything. }

interface

function Twice(pValue: Integer): Integer;
function Greeting(const pName: string): string;

implementation

function Twice(pValue: Integer): Integer;
begin
  Result:= pValue * 2;
end;

function Greeting(const pName: string): string;
begin
  Result:= 'Hello, ' + pName;
end;

end.
