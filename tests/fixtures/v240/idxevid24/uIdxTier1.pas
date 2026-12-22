unit uIdxTier1;

{ index-possibly-out-of-range tier 1 (2.4): six AST-local guard shapes the prover does not accept today.
  A line marked // SILENT Tn is reported on 2.3 and must be silent after tier 1; a line marked // HIT Cn is a
  TP control that must still be reported. The marker sits on the line the rule reports (the write that made
  the index unsafe, the foreign for loop, or the access for an unwritten parameter). }

interface

uses
  System.SysUtils, System.Classes, System.Generics.Collections;

type
  TTier1 = class
  private
    FItems: TArray<Integer>;
    FMap: TArray<Integer>;
    FHits: Integer;
    FDict: TDictionary<string, Integer>;
  public
    function LookupGuarded(const pKey: string): Integer;
    function LookupUnguarded(const pKey: string): Integer;
    function OffsetGuarded(pN: Integer): Integer;
    function MapGuarded: Integer;
    function MapUnguarded: Integer;
    function FailGuarded(const pText: string): Integer;
    function LogGuarded(const pText: string): Integer;
    function AssertedPair(const pA, pB: TArray<Integer>): Integer;
    function UnassertedPair(const pA, pB: TArray<Integer>): Integer;
    function SkipBlanks(const pB: TBytes; pOfs: Integer): Integer;
    function SkipBlanksBefore(const pB: TBytes; pOfs: Integer): Integer;
    function GetItem(Index: Integer): Integer;
    function CountedItem(Index: Integer): Integer;
  end;

implementation

procedure Fail(const pText: string);
begin
  raise Exception.Create(pText);
end;

procedure Note(const pText: string);
begin
  if pText <> '' then
    Writeln(pText);
end;

function IndexIn(const pA: TArray<Integer>; pValue: Integer): Integer;
begin
  for Result:= 0 to High(pA) do
    if pA[Result] = pValue then
      Exit;
  Result:= -1;
end;

{ T1a: `idx > 0` after a -1 sentinel lookup is a stronger test than `idx >= 0`. }
function TTier1.LookupGuarded(const pKey: string): Integer;
var
  I: Integer;
begin
  Result:= 0;
  I:= FDict.GetValueOrDefault(pKey, -1); // SILENT T1a
  if I > 0 then
    Result:= FItems[I];
end;

{ T1a control: no test at all. }
function TTier1.LookupUnguarded(const pKey: string): Integer;
var
  I: Integer;
begin
  I:= FDict.GetValueOrDefault(pKey, -1); // HIT C1a
  Result:= FItems[I];
end;

{ T1a control: `i > 0` on an index that is not call-derived proves nothing about the upper side. }
function TTier1.OffsetGuarded(pN: Integer): Integer;
var
  I: Integer;
begin
  Result:= 0;
  I:= pN - 1; // HIT C1a2
  if I > 0 then
    Result:= FItems[I];
end;

{ T1b: an element of an integer index map behind a sentinel test is call-derived. }
function TTier1.MapGuarded: Integer;
var
  O, N: Integer;
begin
  Result:= 0;
  for O:= 0 to High(FMap) do
  begin
    N:= FMap[O]; // SILENT T1b
    if N >= 0 then
      Inc(Result, FItems[N]);
  end;
end;

{ T1b control: the same map element with no test. }
function TTier1.MapUnguarded: Integer;
var
  O, N: Integer;
begin
  Result:= 0;
  for O:= 0 to High(FMap) do
  begin
    N:= FMap[O]; // HIT C1b
    Inc(Result, FItems[N]);
  end;
end;

{ T1c: a call to a same-file procedure that always raises is a leave. }
function TTier1.FailGuarded(const pText: string): Integer;
var
  I: Integer;
begin
  I:= IndexIn(FItems, Length(pText)); // SILENT T1c
  if I < 0 then
    Fail(pText);
  Result:= FItems[I];
end;

{ T1c control: a procedure that only logs does not leave. }
function TTier1.LogGuarded(const pText: string): Integer;
var
  I: Integer;
begin
  I:= IndexIn(FItems, Length(pText)); // HIT C1c
  if I < 0 then
    Note(pText);
  Result:= FItems[I];
end;

{ T1d: an assertion that two lengths are equal is an equal-length guard. }
function TTier1.AssertedPair(const pA, pB: TArray<Integer>): Integer;
var
  I: Integer;
begin
  Result:= 0;
  Assert(Length(pA) = Length(pB));
  for I:= 0 to High(pA) do // SILENT T1d
    Inc(Result, pB[I]);
end;

{ T1d control: the same loop without the assertion (foreign bound). }
function TTier1.UnassertedPair(const pA, pB: TArray<Integer>): Integer;
var
  I: Integer;
begin
  Result:= 0;
  for I:= 0 to High(pA) do // HIT C1d
    Inc(Result, pB[I]);
end;

{ T1e: upper side guarded against THIS array; the index copies an unwritten parameter and only steps up. }
function TTier1.SkipBlanks(const pB: TBytes; pOfs: Integer): Integer;
var
  P: Integer;
begin
  P:= pOfs; // SILENT T1e
  while (P < Length(pB)) and (pB[P] = 32) do
    Inc(P);
  Result:= P;
end;

{ T1e control: a `- 1` write can go negative. }
function TTier1.SkipBlanksBefore(const pB: TBytes; pOfs: Integer): Integer;
var
  P: Integer;
begin
  P:= pOfs - 1; // HIT C1e
  while (P < Length(pB)) and (pB[P] = 32) do
    Inc(P);
  Result:= P;
end;

{ T1f: a one-statement indexed getter: the access is the routine's contract. }
function TTier1.GetItem(Index: Integer): Integer;
begin
  Result:= FItems[Index]; // SILENT T1f
end;

{ T1f control: two statements -- not a plain accessor, the hint stays. }
function TTier1.CountedItem(Index: Integer): Integer;
begin
  Inc(FHits);
  Result:= FItems[Index]; // HIT C1f
end;

end.
