unit uLocals;

interface

function RoundUp(AValue: Double): Integer;
function OnlyThere(AValue: Integer): Integer;

implementation

function RoundUp(AValue: Double): Integer;
var
  ControlWord: Word; // OK unused-local
  Lost: Integer; // HIT unused-local
begin
  Result := 1;
  asm
    FSTCW ControlWord
    FLDCW ControlWord
  end;
end;

function OnlyThere(AValue: Integer): Integer;
var
  Handle: Integer; // OK unused-local
  Gone: Integer; // HIT unused-local
begin
  Result := AValue;
  {$IFDEF NEVER_DEFINED_HERE}
  Handle := AValue + 1;
  Result := Handle;
  {$ENDIF}
  { Gone was needed here once }
end;

end.