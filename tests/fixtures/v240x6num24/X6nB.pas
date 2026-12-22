unit X6nB;

interface

function P1(X: Integer): Integer;
function P2(X: Int64): Integer; overload;

implementation

function P1(X: Integer): Integer; begin Result:= X; end;
function P2(X: Int64): Integer; begin Result:= 0; end;

end.
