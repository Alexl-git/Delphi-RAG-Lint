unit RcfUnit;

interface

type
  TBox = class
    FV: Integer;
    function Calc: Integer;
  end;

procedure RunAll;

implementation

function Twice(N: Integer): Integer;
begin
  Result := N * 2;
end;

function TBox.Calc: Integer;
begin
  if FV > 0 then
    Result := Twice(FV)
  else
    Result := 0;
end;

procedure RunAll;
var
  B: TBox;
begin
  B := TBox.Create;
  try
    B.FV := Twice(1);
    B.FV := B.Calc;
  finally
    B.Free;
  end;
end;

end.