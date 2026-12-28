unit uBox;

interface

type
  TBox = class
  private const
    WIDE = 2; // OK unused-private-member
    LOST = 3; // HIT unused-private-member
  private
    FRoom: Int64; // OK unused-private-member
    FSpare: Int64; // HIT unused-private-member
  public
    function Mode: string;
  end;

implementation

function TBox.Mode: string;
var
  Room: Int64; // HIT write-only-local
  Rest: Int64; // HIT write-only-local
begin
  Room := 5;
  Rest := 5;
{$IF TBox.WIDE > 1}
  Result := 'wide';
{$ELSEIF (SizeOf(FRoom) = 8) and (SizeOf(Room) = 8)}
  Result := 'other';
{$IFEND}
end;

end.