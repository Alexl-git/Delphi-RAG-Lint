unit uFiIntr;
{ DLTester DLT.CR.ForinEnumeratorRefs: for-in over an array, a dynamic array type, a string and a set:
  the compiler enumerates these itself, so the three implied members bind to the intrinsic. }
interface
procedure RunIntr;
implementation
type
  TFiDigits = set of 0..9;
procedure RunIntr;
var A: TArray<Integer>; D: array of Integer; S: string; St: TFiDigits; X: Integer; C: Char;
begin
  for X in A do
    if X > 0 then Exit;
  for X in D do
    if X > 0 then Exit;
  for C in S do
    if C = 'a' then Exit;
  for X in St do
    if X > 0 then Exit;
end;
end.
