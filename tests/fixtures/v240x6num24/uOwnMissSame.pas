unit uOwnMissSame;

interface

uses
  X6nA, X6nB, Missing.Kit;

procedure Go;

implementation

function P2(X, Y: Double): Integer; overload;
begin
  Result:= 0;
end;

procedure Go;
begin
  P2(1, 2);
end;

end.
