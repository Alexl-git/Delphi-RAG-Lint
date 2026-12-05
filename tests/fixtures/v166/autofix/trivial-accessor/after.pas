unit AfUnit;

interface

procedure RunAll;

implementation

type
  TAfBox = class
  private
    FValue: Integer;
    FName: string;
  public
    property Value: Integer read FValue;
    property Name: string read FName write FName;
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
