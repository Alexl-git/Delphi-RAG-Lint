unit LibC;

interface

uses LibB;

type
  TTone = LibB.TTone;

function Weigh(pValue: Integer): Integer;

implementation

function Weigh(pValue: Integer): Integer;
begin
  Result:= pValue * 2;
end;

end.
