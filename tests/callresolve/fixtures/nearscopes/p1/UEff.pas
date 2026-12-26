unit UEff;

interface

uses
  ULib;

type
  TNum = function: Integer;

var
  GCount: Integer;

function ReadsElement: Integer;
function ReadsElementArg: Integer;
function CopiesNothing(I: Integer): Boolean;
function ReadsPlain: Integer;
procedure ThroughPair(P: PByte);
procedure ThroughPairBack(P: PByte);
function OwnPair: Integer;
function AddsMoney(const A, B: TCash): Boolean;
function AddsPlain(const A, B: TPlainRec): Integer;

implementation

var
  GFuncs: array[0..3] of TNum;
  GList : TArray<TNum>;
  GNums : array[0..3] of Integer;

function ReadsElement: Integer;
begin
  Result:= GFuncs[1];
end;

function ReadsElementArg: Integer;
begin
  Result:= Abs(GList[0]);
end;

function CopiesNothing(I: Integer): Boolean;
begin
  Result:= Assigned(GFuncs[I]);
end;

function ReadsPlain: Integer;
begin
  Result:= GNums[1];
end;

procedure ThroughPair(P: PByte);
var
  N: PByte;
  L: PByte absolute N;
begin
  L:= P;
  N^:= 1;
end;

procedure ThroughPairBack(P: PByte);
var
  N: PByte;
  L: PByte absolute N;
begin
  N:= P;
  L^:= 1;
end;

function OwnPair: Integer;
var
  N: Integer;
  L: Integer absolute N;
begin
  L:= 5;
  Result:= N;
end;

function AddsMoney(const A, B: TCash): Boolean;
begin
  Result:= A = B;
end;

function AddsPlain(const A, B: TPlainRec): Integer;
begin
  Result:= A.X + B.X;
end;

end.