unit Fixture;

interface

procedure Run;

implementation

type
  TBox = class
  private
    FA: Integer;
    FB: Integer;
    function GetB: Integer; // a note
  public
    constructor Create;
    property A: Integer read FA;
    property B: Integer read GetB;
  end;

constructor TBox.Create;
begin
  inherited Create;
  FA:= 1;
  FB:= 2;
end;

function TBox.GetB: Integer;
begin
  Result:= FB;
end;

procedure Run;
var
  Box: TBox;
begin
  Box:= TBox.Create;
  try
    Writeln(Box.A + Box.B);
  finally
    Box.Free;
  end;
end;

end.
