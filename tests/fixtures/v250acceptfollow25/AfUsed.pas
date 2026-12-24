unit AfUsed;

interface

function Draw(H: THandle; T: PWideChar; Len: Integer; Flags: Cardinal): Integer; overload;
function Pick(X: Integer): Integer; overload;

implementation

function Draw(H: THandle; T: PWideChar; Len: Integer; Flags: Cardinal): Integer;
begin
  Result:= 1;
end;

function Pick(X: Integer): Integer;
begin
  Result:= 2;
end;

end.
