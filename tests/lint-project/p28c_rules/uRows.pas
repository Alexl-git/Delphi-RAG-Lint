unit uRows;

interface

uses
  System.Math;

const
  MSG_FIRST = $1000;
  MSG_COUNT = MSG_FIRST + 0;
  BIT_OFFSET = 8 * 1;
type
  TParts = array[0..3] of Byte;
function Glue(const pParts: TParts): Cardinal;
function Low8(pVersion: Cardinal): Cardinal;
function Corner(pX, pY, pWidth: Integer): Integer;

implementation

function Glue(const pParts: TParts): Cardinal;
begin
  Result := Cardinal(pParts[0]) shl 0 or Cardinal(pParts[1]) shl 8;
end;

function Low8(pVersion: Cardinal): Cardinal;
begin
  Result := (pVersion shr 0) and $FF;
end;

function Corner(pX, pY, pWidth: Integer): Integer;
begin
  Result := Max(pX + 0, pX + pWidth);
  Result := Result - (pY - 0) * (pY - pWidth); // HIT
end;

end.
