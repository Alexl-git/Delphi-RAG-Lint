unit AfUnit;

interface

procedure RunAll;

implementation

type
  TAfBox = class
  private
    FValue: Integer;
    function GetValue: Integer;
  public
    property Value: Integer read GetValue;
  end;

function TAfBox.GetValue: Integer;
begin
  Result:= FValue;
end;

procedure RunAll;
var
  B: TAfBox;
begin
  B:= TAfBox.Create;
  try
    if B.GetValue < 0 then Exit;
  finally
    B.Free;
  end;
end;

end.
