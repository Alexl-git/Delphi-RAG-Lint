unit uConcatFixed;

{ concat-in-loop (2.7): a loop whose length the source fixes grows the text by a fixed amount. A line with a HIT mark must be
  reported, every other line must not. }

interface

function Ddl: string;
function ByIndex: string;
function FewDigits: string;
function InlineList: string;
function FreshPerLine(const pLines: TArray<string>): string;
function ManyTimes: string;
function FixedInsideOpen(const pLines: TArray<string>): string;
function ThreeTimesPerLine(const pLines: TArray<string>): string;
function OpenArray(const pNames: array of string): string;
function LocalHidesConst: string;
function LocalConst: string;

implementation

const
  NAMES: array[0..2] of string = ('A', 'B', 'C');
  TEN = 'x';

function Ddl: string;
begin
  Result:= '';
  for var N: string in NAMES do
  begin
    Result:= Result + 'CREATE TABLE ' + N;
    if N <> 'A' then
      Result:= Result + ';';
  end;
end;

function ByIndex: string;
var
  I: Integer;
begin
  Result:= '';
  for I:= Low(NAMES) to High(NAMES) do
    Result:= Result + NAMES[I];
end;

function FewDigits: string;
var
  I: Integer;
begin
  Result:= '';
  for I:= 1 to 8 do
    Result:= Result + TEN;
end;

function InlineList: string;
begin
  Result:= '';
  for var S: string in ['a', 'b'] do
    Result:= Result + S;
end;

function FreshPerLine(const pLines: TArray<string>): string;
var
  L, Row: string;
begin
  for L in pLines do
  begin
    Row:= L;
    for var N: string in NAMES do
      Row:= Row + N;
    Result:= Row;
  end;
end;

function ManyTimes: string;
var
  I: Integer;
begin
  Result:= '';
  for I:= 1 to 100000 do
    Result:= Result + TEN; // HIT
end;

function FixedInsideOpen(const pLines: TArray<string>): string;
var
  L: string;
begin
  Result:= '';
  for L in pLines do
    for var N: string in NAMES do
      Result:= Result + N + L; // HIT
end;

function ThreeTimesPerLine(const pLines: TArray<string>): string;
var
  I: Integer;
  L: string;
begin
  Result:= '';
  for L in pLines do
    for I:= 1 to 3 do
      Result:= Result + L; // HIT
end;

function OpenArray(const pNames: array of string): string;
var
  I: Integer;
begin
  Result:= '';
  for I:= Low(pNames) to High(pNames) do
    Result:= Result + pNames[I]; // HIT
end;

function LocalHidesConst: string;
var
  NAMES: TArray<string>;
  S: string;
begin
  Result:= '';
  for S in NAMES do
    Result:= Result + S; // HIT
end;

function LocalConst: string;
const
  PARTS: array[0..1] of string = ('a', 'b');
begin
  Result:= '';
  for var S: string in PARTS do
    Result:= Result + S;
end;

end.
