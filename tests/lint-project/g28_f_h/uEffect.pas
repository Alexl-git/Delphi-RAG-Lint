unit uEffect;

interface

type
  TCursor = class
  private
    FPos: Integer;
    procedure Step;
    procedure Advance;
    function GetNext: Integer;
  public
    property Next: Integer read GetNext; // HIT property-getter-with-effect
  end;

implementation

procedure TCursor.Step;
begin
  Inc(FPos);
end;

procedure TCursor.Advance;
begin
  Step;
end;

function TCursor.GetNext: Integer;
begin
  Advance;
  Result := FPos;
end;

end.
