unit uLoops;

interface

uses
  System.Classes;

implementation

procedure Cleared(P: PByteArray; Count: Cardinal);
var
  I: Cardinal;
begin
  for I := 0 to Count - 1 do // HIT
    P^[I] := 0;
end;

procedure Listed(L: TStrings);
var
  I: LongWord;
begin
  for I := 0 to L.Count - 1 do // HIT
    Writeln(L[I]);
end;

procedure WithPred(P: PByteArray; Count: Integer);
var
  I: Cardinal;
begin
  for I := 0 to Pred(Count) do // HIT
    P^[I] := 0;
end;

{ a signed counter }
procedure Signed(P: PByteArray; Count: Integer);
var
  I: Integer;
begin
  for I := 0 to Count - 1 do
    P^[I] := 0;
end;

{ tested before }
procedure Tested(P: PByteArray; Count: Cardinal);
var
  I: Cardinal;
begin
  if Count = 0 then
    Exit;
  for I := 0 to Count - 1 do
    P^[I] := 0;
end;

{ never 0 }
procedure Fixed;
var
  I: Cardinal;
  A: array[0..7] of Byte;
begin
  for I := 0 to Length(A) - 1 do
    A[I] := 0;
  for I := 0 to SizeOf(A) - 1 do
    A[I] := 1;
end;

{ no subtraction }
procedure ToTheEnd(P: PByteArray; Last: Cardinal);
var
  I: Cardinal;
begin
  for I := 0 to Last do
    P^[I] := 0;
end;

end.