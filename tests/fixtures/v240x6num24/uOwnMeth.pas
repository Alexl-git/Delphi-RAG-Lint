unit uOwnMeth;

interface

uses
  X6nA, X6nB;

type
  TK = class
    procedure Go;
  end;

implementation

function P1(X: Double): Integer; overload;
begin
  Result:= 0;
end;

procedure TK.Go;
begin
  P1(1);
end;

end.
