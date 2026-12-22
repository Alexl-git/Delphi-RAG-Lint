unit uLib;

interface

function UsedInApp: Integer;
function UsedOnlyByTests: Integer;
function UsedByNobody: Integer;

implementation

function UsedInApp: Integer;
begin
  Result:= 1;
end;

function UsedOnlyByTests: Integer;
begin
  Result:= 2;
end;

function UsedByNobody: Integer;
begin
  Result:= 3;
end;

end.