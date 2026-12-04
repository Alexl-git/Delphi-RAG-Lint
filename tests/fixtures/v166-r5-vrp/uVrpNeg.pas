unit uVrpNeg;

{ 1.66 R5 fixture: variant-record-punning must stay SILENT in this whole unit. Every routine is
  the negative twin of a uVrpPos shape. Pinned by tests\autotest\run_v166_R5_variant_punning.ps1. }

interface

uses
  System.SysUtils;

type
  TNum = record
    case Integer of
      0: (I: Integer);
      1: (S: Single);
  end;
  PNum = ^TNum;

  TPair = record
    Tag: Byte;
    case Kind: Byte of
      0: (Lo, Hi: Word);
      1: (Whole: Cardinal);
  end;

  TBox = record
    procedure Clear;
    case Integer of
      0: (L: Int64);
      1: (D: Double);
  end;

  TPlain = record
    A, B: Integer;
  end;

  THold = class
  private
    FRec: TNum;
    procedure Refresh;
  public
    function NoPun: Integer;
  end;

function SameField: Integer;
function SameBranch: Word;
function ReadFirst: Integer;
function TwoVars: Integer;
function Rewritten: Integer;
function WholeAssign: Integer;
function VarArg: Integer;
function MethodCall: Double;
function Exclusive(ACond: Boolean): Integer;
function CaseArms(AKind: Integer): Integer;
function ExitAfter(ACond: Boolean): Integer;
function TagAndFixed: Cardinal;
function Subscript: Integer;
function PointerCast(AValue: Integer): Single;
function Plain: Integer;
function WithBody: Integer;
function RaiseAfter: Integer;

implementation

procedure TBox.Clear;
begin
  L := 0;
end;

function SameField: Integer;
var
  N: TNum;
begin
  N.I := 1;
  Result := N.I;
end;

function SameBranch: Word;
var
  R: TPair;
begin
  R.Lo := 1;
  Result := R.Hi;
end;

function ReadFirst: Integer;
var
  N: TNum;
begin
  Result := N.I;
  N.S := 1.5;
end;

function TwoVars: Integer;
var
  A, B: TNum;
begin
  B.I := 0;
  A.S := 1.5;
  Result := B.I;
end;

function Rewritten: Integer;
var
  N: TNum;
begin
  N.S := 1.5;
  N.I := 2;
  Result := N.I;
end;

function WholeAssign: Integer;
var
  N, M: TNum;
begin
  M.I := 3;
  N.S := 1.5;
  N := M;
  Result := N.I;
end;

function VarArg: Integer;
var
  N: TNum;
begin
  N.S := 1.5;
  FillChar(N, SizeOf(N), 0);
  Result := N.I;
end;

function MethodCall: Double;
var
  B: TBox;
begin
  B.L := 1;
  B.Clear;
  B.D := 0;
  Result := B.D;
end;

function Exclusive(ACond: Boolean): Integer;
var
  N: TNum;
begin
  Result := 0;
  if ACond then
    N.S := 1.5
  else
    Result := N.I;
end;

function CaseArms(AKind: Integer): Integer;
var
  N: TNum;
begin
  Result := 0;
  case AKind of
    0: N.S := 1.5;
    1: Result := N.I;
  end;
end;

function ExitAfter(ACond: Boolean): Integer;
var
  N: TNum;
begin
  N.I := 0;
  if ACond then
  begin
    N.S := 1.5;
    Exit(0);
  end;
  Result := N.I;
end;

function TagAndFixed: Cardinal;
var
  R: TPair;
begin
  R.Kind := 1;
  R.Tag := 2;
  R.Whole := 0;
  Result := R.Whole;
end;

function Subscript: Integer;
var
  Arr: array[0..1] of TNum;
begin
  Arr[0].S := 1.5;
  Result := Arr[0].I;
end;

function PointerCast(AValue: Integer): Single;
begin
  Result := PNum(@AValue).S;
end;

function Plain: Integer;
var
  P: TPlain;
begin
  P.A := 1;
  Result := P.B;
end;

function WithBody: Integer;
var
  N: TNum;
begin
  with N do
  begin
    S := 1.5;
    Result := I;
  end;
end;

function RaiseAfter: Integer;
var
  N: TNum;
begin
  N.S := 1.5;
  raise Exception.Create('stop');
end;

procedure THold.Refresh;
begin
  FRec.I := 0;
end;

function THold.NoPun: Integer;
begin
  FRec.S := 1.5;
  Refresh;
  Result := FRec.I;
end;

end.