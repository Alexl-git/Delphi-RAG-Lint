unit AfUnit;

interface

procedure RunAll;

implementation

type
  TAfBox = class
  private
    FValue: Integer;
    FName: string;
    function GetValue: Integer;
    procedure SetName(const Value: string);
  public
    property Value: Integer read GetValue;
    property Name: string read FName write SetName;
  end;

function TAfBox.GetValue: Integer;
begin
  Result:= FValue;
end;

procedure TAfBox.SetName(const Value: string);
begin
  FName:= Value;
end;

procedure RunAll;
var
  B: TAfBox;
begin
  B:= TAfBox.Create;
  try
    B.Name:= 'x';
    if B.Value < 0 then Exit;
  finally
    B.Free;
  end;
end;

end.
