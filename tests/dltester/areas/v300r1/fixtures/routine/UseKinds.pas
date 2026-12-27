unit UseKinds;
interface
uses
  Kinds;
procedure Run(P: Pointer);
procedure Run2(P: Pointer);
implementation
procedure Run(P: Pointer);
type
  TTri = packed record
    Red: Byte;
  end;
  PArr = ^TArr;
  TArr = array [0..9] of TTri;
var
  L: PArr;
  A: TArr;
  T: TTri;
begin
  L := P;
  L[1].Red := 2;
  A[1].Red := 2;
  T.Red := 3;
end;
procedure Run2(P: Pointer);
var
  L: PArr;
begin
  L := P;
  L[1].Red := 2;
end;
function Same(A: Integer): Integer;
begin
  Result := A;
end;
procedure Run3(P: Pointer);
type
  TOneCall = function(A: Integer): Integer;
  TOwn = record
    Blue: Byte;
  end;
  POwn = ^TOwn;
var
  C: TOneCall;
begin
  C := Same;
  POwn(P).Blue := 1;
  if C(1) = 1 then Exit;
end;
procedure Run4;
type
  TOneCall = function(A: Integer): Integer;
var
  D: TOneCall;
begin
  D := Same;
  if D(1) = 1 then Exit;
end;
type
  TCount = Cardinal;
  TCountHelper = record helper for TCount
    function Size(const A: string): Integer;
  end;
function TCountHelper.Size(const A: string): Integer;
begin
  Result:= Length(A);
end;
end.
