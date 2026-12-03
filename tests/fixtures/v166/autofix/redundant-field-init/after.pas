unit AfUnit;

interface

type
  TBox = class
  private
    FCount: Integer;
    FName: string;
    FItem: TObject;
    FOn: Boolean;
    FKeep: Integer;
  public
    constructor Create;
  end;

procedure RunAll;

implementation

constructor TBox.Create;
begin
  inherited Create;
  FKeep:= 5;
end;

procedure RunAll;
var
  B: TBox;
begin
  B:= TBox.Create;
  B.Free;
end;

end.