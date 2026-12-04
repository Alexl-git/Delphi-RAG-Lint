unit uUse;

interface

type
  TB = class
  public
    function Count: Integer;
  end;

  TA = class
  public
    function GetB(X: Integer): TB;
  end;

function MakeA: TA;
function MakeB: TB;
function Twice(X: Integer): Integer;

implementation

function TB.Count: Integer;
begin
  Result:= 1;
end;

function TA.GetB(X: Integer): TB;
begin
  Result:= nil;
end;

function MakeA: TA;
begin
  Result:= nil;
end;

function MakeB: TB;
begin
  Result:= nil;
end;

function Twice(X: Integer): Integer;
begin
  Result:= X * 2;
end;

procedure Work(A: TA);
var
  N: Integer;
begin
  N:= A.GetB(1).Count; // C1
  N:= MakeA().GetB(2).Count; // C2
  N:= A.GetB(Twice(3)).Count; // C3
  N:= MakeB().Count; // B1
  A.GetB(4); // N1
  if N > 0 then
    Exit;
end;

end.
