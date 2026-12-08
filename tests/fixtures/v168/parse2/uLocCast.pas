unit uLocCast;

interface

type
  TUnitBytes = packed record
    B: array [1 .. 8] of Byte;
  end;
  PUnitBytes = ^TUnitBytes;

function FromLocal(const AValue: Double): Byte;
function FromMem(const AMemory: PByte): Byte;
function FromOuter(const AValue: Double): Byte;
function FromUnit(const AValue: Double): Byte;
function CallsReal(const AValue: Double): Byte;
function NotInScope(const AValue: Double): Byte;

implementation

function PReal(const A: Pointer): Byte;
begin
  Result := 0;
end;

function FromLocal(const AValue: Double): Byte;
type
  TLocBytes = packed record
    case Integer of
      0: (D: Double);
      1: (B: array [1 .. 8] of Byte);
  end;
  PLocBytes = ^TLocBytes;
begin
  Result := PLocBytes(@AValue)^.B[2];
end;

function FromMem(const AMemory: PByte): Byte;
type
  TMemBytes = packed record
    B: array [1 .. 8] of Byte;
  end;
  PMemBytes = ^TMemBytes;
begin
  Result := PMemBytes(AMemory).B[3];
end;

function FromOuter(const AValue: Double): Byte;
type
  TOutBytes = packed record
    B: array [1 .. 8] of Byte;
  end;
  POutBytes = ^TOutBytes;

  function Inner: Byte;
  begin
    Result := POutBytes(@AValue)^.B[4];
  end;

begin
  Result := Inner;
end;

function FromUnit(const AValue: Double): Byte;
begin
  Result := PUnitBytes(@AValue)^.B[5];
end;

function CallsReal(const AValue: Double): Byte;

  function PNested(const A: Pointer): Byte;
  begin
    Result := 1;
  end;

begin
  Result := PReal(@AValue) + PNested(@AValue);
end;

function NotInScope(const AValue: Double): Byte;
begin
  Result := PLocBytes(@AValue)^.B[6];
end;

end.