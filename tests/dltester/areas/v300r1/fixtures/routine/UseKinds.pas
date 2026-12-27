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
end.
