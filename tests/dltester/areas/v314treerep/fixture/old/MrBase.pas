unit MrBase;

interface

function Depth(pValue: Integer): Integer;
function Moved(pValue: Integer): Integer;
function Mix(pValue: Integer): Integer;

implementation

function Depth(pValue: Integer): Integer;
begin
  Result:= pValue;
end;

function Moved(pValue: Integer): Integer;
begin
  Result:= pValue;
end;

function Mix(pValue: Integer): Integer;
begin
  Result:= pValue;
end;

end.
