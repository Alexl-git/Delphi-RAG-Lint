unit X6nA;

interface

function P1(X: Integer): Integer; overload;
function P2(X: Integer): Integer; overload;

implementation

function P1(X: Integer): Integer; begin Result:= X; end;
function P2(X: Integer): Integer; begin Result:= X; end;

end.
