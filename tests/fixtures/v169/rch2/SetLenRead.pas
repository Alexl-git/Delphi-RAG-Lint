unit SetLenRead;

{ v169 RC-H-2 fixture for setlength-uninitialized-read (#31). A line marked FIRE must report; a line marked NEAR-MISS must not. }

interface

function Padded(N: Integer): string;
function PaddedExit(N: Integer): string;
function Raw(N: Integer): AnsiString;
function FilledFirst(N: Integer): string;
function ElementWrite(N: Integer): string;
function ArrayRead(N: Integer): TArray<Integer>;
function ParamRead(S: string; N: Integer): string;
function Concat(N: Integer): string;
function Zero: string;
function Assigned2(N: Integer): string;
function WithNested(N: Integer): string;
function Later(N: Integer): string;

implementation

uses
  System.SysUtils;

var
  GText: string;

function Padded(N: Integer): string;
var
  S: string;
begin
  SetLength(S, N);
  Result:= S;  // FIRE setlength-uninitialized-read
end;

function PaddedExit(N: Integer): string;
var
  S: string;
  K: Integer;
begin
  SetLength(S, N);
  K:= N * 2;
  Exit(S);  // FIRE setlength-uninitialized-read
end;

function Raw(N: Integer): AnsiString;
var
  B: AnsiString;
begin
  SetLength(B, N);
  Result:= B;  // FIRE setlength-uninitialized-read
end;

function FilledFirst(N: Integer): string;
var
  S: string;
begin
  SetLength(S, N);
  FillChar(PChar(S)^, N * SizeOf(Char), 0);
  Result:= S;  // NEAR-MISS: filled before the read
end;

function ElementWrite(N: Integer): string;
var
  S: string;
  I: Integer;
begin
  SetLength(S, N);
  for I:= 1 to N do S[I]:= ' ';
  Result:= S;  // NEAR-MISS: every element written in the loop
end;

function ArrayRead(N: Integer): TArray<Integer>;
var
  A: TArray<Integer>;
begin
  SetLength(A, N);
  Result:= A;  // NEAR-MISS: a dynamic array is zero-filled by the RTL
end;

function ParamRead(S: string; N: Integer): string;
begin
  SetLength(S, N);
  Result:= S;  // NEAR-MISS: a parameter keeps its old characters
end;

function Concat(N: Integer): string;
var
  S: string;
begin
  SetLength(S, N);
  Result:= S + 'x';  // NEAR-MISS: not a whole read (first cut)
end;

function Zero: string;
var
  S: string;
begin
  SetLength(S, 0);
  Result:= S;  // NEAR-MISS: length 0
end;

function Assigned2(N: Integer): string;
var
  S: string;
begin
  S:= 'abc';
  SetLength(S, N);
  Result:= S;  // NEAR-MISS: S had content before the SetLength
end;

function WithNested(N: Integer): string;
var
  S: string;

  procedure Fill;
  begin
    S:= StringOfChar(' ', N);
  end;

begin
  SetLength(S, N);
  Fill;
  Result:= S;  // NEAR-MISS: a nested routine may write S
end;

function Later(N: Integer): string;
var
  S: string;
begin
  SetLength(GText, N);
  GText:= GText;  // NEAR-MISS: a unit variable, not a local
  SetLength(S, N);
  if N > 0 then
    Result:= S  // NEAR-MISS: the read is nested in an if (first cut)
  else
    Result:= '';
end;

end.
