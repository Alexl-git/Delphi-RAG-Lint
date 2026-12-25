unit uPointerMath;

{ sizeof-pointer-assumption: a multiple of the size is no comparison (PREC28-B). }

interface

function FourSlots: Integer;
function IsNarrow: Boolean;

implementation

function FourSlots: Integer;
begin
  Result:= SizeOf(Pointer) * 4;
end;

function IsNarrow: Boolean;
begin
  Result:= SizeOf(Pointer) = 4; // HIT
end;

end.
