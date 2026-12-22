unit uOwnSwap;

interface

uses
  X6nB, X6nA;

procedure Go;

implementation

function P1(X: Double): Integer; overload;
begin
  Result:= 0;
end;

procedure Go;
begin
  P1(1);
end;

end.
