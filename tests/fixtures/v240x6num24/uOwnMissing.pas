unit uOwnMissing;

interface

uses
  X6nA, X6nB, Missing.Kit;

procedure Go;

implementation

function P2(X: Double): Integer; overload;
begin
  Result:= 0;
end;

procedure Go;
begin
  P2(1);
end;

end.
