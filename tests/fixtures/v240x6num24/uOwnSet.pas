unit uOwnSet;

interface

uses
  X6nA, X6nB;

procedure Go;

implementation

function P1(X: Double): Integer; overload;
begin
  Result:= 0;
end;

procedure Go;
begin
  P1(1);
  X6nA.P1(1);
  X6nB.P1(1);
end;

end.
