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
function LowCode(pCode: Cardinal): Cardinal;
function ThirdOctet(const pParts: TParts): Byte;
procedure StartValues(pSeed: Cardinal; var pFirst, pSecond, pThird: Cardinal);
function Unmoved(pTop: Cardinal): Cardinal;

implementation

const
  CODE_MASK = $FFFFFF;
  PRIME = 2654435761;

function LowCode(pCode: Cardinal): Cardinal;
begin
  Result := (pCode and CODE_MASK) shr 0;
end;

function ThirdOctet(const pParts: TParts): Byte;
begin
  Result := Byte((pParts[1] shr 2) or (pParts[2] shr 0));
end;

procedure StartValues(pSeed: Cardinal; var pFirst, pSecond, pThird: Cardinal);
begin
  pFirst := pSeed + PRIME;
  pSecond := pSeed + 0;
  pThird := pSeed - PRIME;
end;

function Unmoved(pTop: Cardinal): Cardinal;
begin
  Result := pTop shr 0; // HIT
end;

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
