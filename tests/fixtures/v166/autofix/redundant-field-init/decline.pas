unit AfUnit;

interface

type
  TBox = class
  private
    FCount: Integer;
    FName: string;
  public
    constructor Create;
  end;

procedure RunAll;

implementation

constructor TBox.Create;
begin
  inherited Create;
  FCount:= 0; FName:= '';
end;

procedure RunAll;
var
  B: TBox;
begin
  B:= TBox.Create;
  B.Free;
end;

end.