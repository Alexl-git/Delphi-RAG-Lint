unit EfInitList;

interface

type
  TNames = class
  private
    FCount: Integer;
  public
    procedure Add;
    property Count: Integer read FCount;
  end;

procedure RegisterName;

var
  Registered: Integer;

implementation

procedure TNames.Add;
begin
  FCount:= FCount + 1;
end;

procedure RegisterName;
begin
  Registered:= Registered + 1;
end;

end.
