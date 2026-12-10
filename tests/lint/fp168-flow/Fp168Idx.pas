unit Fp168Idx;

{ FP168-FLOW / FP151-6 (INBOX-orm3-fp-hunt-151.md:348-396): the four false-positive shapes of
  index-possibly-out-of-range and the missed true positive, each in a fresh form.
  *Silent = must not be reported as a warning, *Fire = must be reported. }

interface

uses Generics.Collections;

type
  TIntMap = TDictionary<string, Integer>;

procedure OverAllocSilent(const Data: array of Integer);
function CountInvariantSilent(ColCount: Integer): Integer;
function MapDomainHint(M: TIntMap; const Key: string): string;
procedure CallExitCap;
function MissedForeignFire(const Hist: array of Integer): Integer;
procedure OverReadFire(const Data: array of Integer);

implementation

const
  Conv: array[0..4] of Integer = (0, 1, 2, 3, 4);
  Names: array[1..8] of string = ('a', 'b', 'c', 'd', 'e', 'f', 'g', 'h');

{ FP 1 (BASICSF:1383-1394): SetLength over-allocates by two; J reaches High(Data) + 1 }
procedure OverAllocSilent(const Data: array of Integer);
var
  Flags: array of Boolean;
  J: Integer;
begin
  SetLength(Flags, High(Data) - Low(Data) + 3);
  J := 0;
  while Flags[J] and (J <= High(Data)) do
    Inc(J);
end;

{ FP 2 (Blueprint4.ViewModel:1721-1772): Cnt grows at most once per iteration of a loop whose trip
  count is below the array length }
function CountInvariantSilent(ColCount: Integer): Integer;
var
  Rows: array of Integer;
  Cnt: Integer;
  K: Integer;
begin
  SetLength(Rows, ColCount);
  Cnt := 0;
  for K := 2 to ColCount - 1 do
  begin
    if K mod 3 = 0 then
      Continue;
    Rows[Cnt] := K;
    Inc(Cnt);
  end;
  Result := Cnt;
end;

{ FP 3 (uJobList:997-1000): an index read from a map with a one-sided guard; the value domain is
  not visible to a local rule -- reported as a HINT, never a warning }
function MapDomainHint(M: TIntMap; const Key: string): string;
var
  Col: Integer;
begin
  Result := '';
  Col := M.GetValueOrDefault(Key, -1);
  if Col > 0 then
    Result := Names[Col];
end;

{ FP 4 (GAGEFRM2:417-427): the Exit guard `if j > High(A) - 1 then ... Exit` caps j at High(A) }
procedure ExitCapSilent(var Parts: array of string; const S: string);
var
  J: Integer;
  P: Integer;
begin
  J := Low(Parts);
  for P := 1 to Length(S) do
    if S[P] = ',' then
    begin
      Inc(J);
      if J > (High(Parts) - 1) then
      begin
        Parts[J] := Copy(S, P + 1, MaxInt);
        Exit;
      end;
    end
    else
      Parts[J] := Parts[J] + S[P];
end;

procedure CallExitCap;
var
  Tokens: array[0..10] of string;
begin
  ExitCapSilent(Tokens, 'a,b,c');
end;

{ missed TP (uINSPRSLT:5575): the loop array is in range, the FOREIGN array Conv[0..4] is not }
function MissedForeignFire(const Hist: array of Integer): Integer;
var
  I: Integer;
begin
  I := 0;
  while (I <= 4) and (Hist[I] = 0) do
    Inc(I);
  Result := Conv[I];
end;

{ positive control: reads one past the last element }
procedure OverReadFire(const Data: array of Integer);
var
  Flags: array of Boolean;
  J: Integer;
begin
  SetLength(Flags, Length(Data));
  J := 0;
  while (J <= Length(Data)) and Flags[J] do
    Inc(J);
end;

end.