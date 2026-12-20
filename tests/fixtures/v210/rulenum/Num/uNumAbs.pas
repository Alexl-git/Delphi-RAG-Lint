unit uNumAbs;

interface

implementation

uses
  System.SysUtils, System.Hash;

procedure Bad(const S: string; Size: Integer; P: Boolean);
var
  I, N: Integer;
  L: Int64;
begin
  N := Abs(Low(Integer));                                     { constant-bad }
  L := Abs(Low(Int64));                                       { int64-bad }
  I := Low(Integer);
  N := N + Abs(I);                                            { variable-bad }
  I := Low(Integer);
  L := L - (-I);                                              { negation-bad }
  N := N + Abs(S.GetHashCode) mod Size;                       { hash-bad }
  N := N + Abs(THashBobJenkins.GetHashValue(S)) mod Size;     { hash-call-bad }
  Writeln(N, L);
end;

procedure Good(const S: string; Size: Integer; P: Boolean);
var
  I, N: Integer;
  L: Int64;
begin
  N := Abs(Low(SmallInt)) + Abs(-5);
  N := N + Abs(S.GetHashCode mod Size);                       { remainder first }
  N := N + (S.GetHashCode and MaxInt) mod Size;
  L := Low(Integer);
  L := Abs(L);                                                { fits in 64 bits }
  I := Low(Integer);
  if P then I := 5;
  N := N + Abs(I);                                            { on one path only }
  I := Low(Integer);
  if I > Low(Integer) then N := N + Abs(I);                   { tested }
  Writeln(N, L);
end;

end.