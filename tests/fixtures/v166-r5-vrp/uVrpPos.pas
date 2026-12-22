unit uVrpPos;

{ 1.66 R5 fixture: variant-record-punning MUST fire on every line marked FIRE (and nowhere else).
  Pinned by tests\autotest\run_v166_R5_variant_punning.ps1, which reads the expected lines from
  the markers. A FIRE line reads one branch of a variant part through the same receiver that an
  earlier write (on some path) left in another branch of that part. }

interface

type
  TNum = record
    case Integer of
      0: (I: Integer);
      1: (S: Single);
  end;

  TPair = record
    Tag: Byte;
    case Kind: Byte of
      0: (Lo, Hi: Word);
      1: (Whole: Cardinal);
  end;

  TSwap = packed record
    case Integer of
      1: (Value: Integer);
      2: (B: array[1..4] of Byte);
  end;

  TNest = record
    case Integer of
      0: (A: Integer;
          case Byte of
            0: (X: Word);
            1: (Y: SmallInt));
      1: (Z: Int64);
  end;

  TSelfPun = record
    function Bits: Integer;
    case Integer of
      0: (FI: Integer);
      1: (FS: Single);
  end;

  THold = class
  private
    FRec: TNum;
  public
    function Pun: Integer;
  end;

function Bits(AValue: Single): Integer;
function Halves(AValue: Cardinal): Word;
function Swap(AValue: Integer): Integer;
function LoopPun(ACount: Integer): Integer;
function MaybePun(ACond: Boolean): Integer;
function NestPun: Integer;
function ResultPun(AValue: Single): TNum;
function ElementRead: Integer;

implementation

function Bits(AValue: Single): Integer;
var
  N: TNum;
begin
  N.S := AValue;
  Result := N.I;   // FIRE
end;

function Halves(AValue: Cardinal): Word;
var
  R: TPair;
begin
  R.Whole := AValue;
  Result := R.Hi;   // FIRE
end;

function Swap(AValue: Integer): Integer;
var
  T: TSwap;
begin
  T.B[1] := Byte(AValue shr 24);
  T.B[2] := Byte(AValue shr 16);
  T.B[3] := Byte(AValue shr 8);
  T.B[4] := Byte(AValue);
  Result := T.Value;   { byte-order overlay (Integer over 4 bytes): silent since 2.3 }
end;

function LoopPun(ACount: Integer): Integer;
var
  N: TNum;
  K: Integer;
begin
  Result := 0;
  for K := 1 to ACount do
  begin
    Result := Result + N.I;   // FIRE
    N.S := K;
  end;
end;

function MaybePun(ACond: Boolean): Integer;
var
  N: TNum;
begin
  N.I := 0;
  if ACond then
    N.S := 1.5;
  Result := N.I;   // FIRE
end;

function NestPun: Integer;
var
  V, W: TNest;
begin
  V.X := 7;
  Result := V.Y;   // FIRE
  W.Z := 9;
  Result := Result + W.X;   // FIRE
end;

function ResultPun(AValue: Single): TNum;
var
  K: Integer;
begin
  Result.S := AValue;
  K := Result.I;   // FIRE
  Result.I := K;
end;

{ an element access on the right side READS its branch (the byte view of the Integer); the read of
  Value after it is not punning: the element read wrote nothing }
function ElementRead: Integer;
var
  T: TSwap;
  X: Byte;
begin
  T.Value := 0;
  X := T.B[1];   { byte-order overlay: silent since 2.3 }
  Result := T.Value + X;
end;

function TSelfPun.Bits: Integer;
begin
  FS := 2.5;
  Result := FI;   // FIRE
end;

function THold.Pun: Integer;
begin
  FRec.S := 1.5;
  Result := FRec.I;   // FIRE
end;

end.