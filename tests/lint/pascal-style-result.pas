unit PascalStyleResult;

interface

type
  TBox = class
    FV: Integer;
    function Calc: Integer;
    class function Make: TBox;
  end;

  TParser = class
    function Result: Integer;
  end;

implementation

function F: Integer;
begin
  F := 1;
end;

function TBox.Calc: Integer;
begin
  if FV > 0 then
    Calc := FV
  else
    Calc := 0;
end;

class function TBox.Make: TBox;
begin
  Make := TBox.Create;
end;

function Good: Integer;
begin
  Result := 1;
end;

function Outer: Integer;
  procedure SetIt;
  begin
    Outer := 5;
  end;
begin
  SetIt;
  Result := 0;
end;

function G(N: Integer): Integer;
begin
  if N = 0 then
    G := 0
  else
    G := G(N - 1) + 1;
end;

function H: Integer;
var
  Result: Integer;
begin
  Result := 2;
  H := Result;
end;

function W(B: TBox): Integer;
begin
  with B do
    W := FV;
end;

function L: Integer;
var
  P: TFunc<Integer>;
begin
  P := function: Integer
    begin
      L := 3;
      Result := 4;
    end;
  L := P();
end;

function TParser.Result: Integer;
begin
  Result := 7;
end;

procedure NotAFunction;
var
  NotAFunction2: Integer;
begin
  NotAFunction2 := 1;
end;

end.