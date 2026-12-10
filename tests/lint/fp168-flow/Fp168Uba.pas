unit Fp168Uba;

{ FP168-FLOW / ORM3S-11 (uGenericTableRoute.pas:398-429): a static array filled element-wise in a
  for loop over a constant range is defined afterwards; used-before-assignment must stay silent.
  Routines named *Fire are positive controls (the rule must still report them). }

interface

uses Classes, SysUtils;

type
  TKind = (kA, kB, kC);
  TGapKind = (gA = 1, gB = 5);

procedure LoopFillSilent(L: TList);
procedure LoopFillBlockSilent(L: TList);
procedure LoopFillNestedReadSilent(L: TList);
procedure NeverFilledFire(L: TList);
function ScalarFire(L: TList): TObject;
function EnumCaseFullSilent(K: TKind): Integer;
function EnumCaseRaiseArmSilent(K: TKind): Integer;
function EnumCaseScopedExitSilent(K: TKind): Integer;
function EnumCaseMissingFire(K: TKind): Integer;
function EnumCaseArmSkipsFire(K: TKind; B: Boolean): Integer;
function EnumCaseRangeFire(K: TKind): Integer;
function EnumCaseGapFire(K: TGapKind): Integer;
function LoopFillOtherRangeFire(L: TList): Integer;
function LoopFillShadowFire(L: TList): Integer;

implementation

const
  Cols: array[0..3] of string = ('A', 'B', 'C', 'D');

procedure LoopFillSilent(L: TList);
var
  Items: array[0..3] of TObject;
  I: Integer;
begin
  for I := 0 to High(Cols) do
    Items[I] := L[I];
  for I := 0 to High(Cols) do
    if Items[I] <> nil then
      L.Add(Items[I]);
end;

procedure LoopFillBlockSilent(L: TList);
var
  Items: array[0..3] of TObject;
  Cnt: Integer;
  I: Integer;
begin
  Cnt := 0;
  for I := 0 to High(Cols) do
  begin
    Items[I] := L[I];
    if Items[I] <> nil then
      Inc(Cnt);
  end;
  if Cnt = 0 then
    Exit;
  for I := 0 to High(Cols) do
    if Items[I] <> nil then
      L.Add(Items[I]);
end;

procedure LoopFillNestedReadSilent(L: TList);
var
  Items: array[0..3] of TObject;
  I: Integer;
  K: Integer;
begin
  for I := 0 to 3 do
    Items[I] := L[I];
  K := 0;
  try
    while K < L.Count do
    begin
      if L.Count > 2 then
        for I := 0 to High(Cols) do
          if (Items[I] <> nil) and (Items[I] <> L[K]) then
            L.Add(Items[I]);
      Inc(K);
    end;
  finally
    L.Pack;
  end;
end;

procedure NeverFilledFire(L: TList);
var
  Items: array[0..3] of TObject;
  I: Integer;
begin
  for I := 0 to High(Cols) do
    if Items[I] <> nil then
      L.Add(Items[I]);
end;

function ScalarFire(L: TList): TObject;
var
  P: TObject;
begin
  Result := P;
end;

function EnumCaseFullSilent(K: TKind): Integer;
var
  P: Integer;
begin
  case K of
    kA: P := 1;
    kB: P := 2;
    kC: P := 3;
  end;
  Result := P;
end;

function EnumCaseRaiseArmSilent(K: TKind): Integer;
var
  P: Integer;
begin
  case K of
    kA, kB: P := 1;
    kC: raise EInvalidOp.Create('kC');
  end;
  Result := P;
end;

function EnumCaseScopedExitSilent(K: TKind): Integer;
var
  P: Integer;
begin
  Result := 0;
  case K of
    TKind.kA:
      begin
        P := 1;
        Inc(Result);
      end;
    TKind.kB: P := 2;
    TKind.kC: Exit;
  end;
  Result := Result + P;
end;

function EnumCaseMissingFire(K: TKind): Integer;
var
  P: Integer;
begin
  case K of
    kA: P := 1;
    kB: P := 2;
  end;
  Result := P;
end;

function EnumCaseArmSkipsFire(K: TKind; B: Boolean): Integer;
var
  P: Integer;
begin
  case K of
    kA: P := 1;
    kB: P := 2;
    kC: if B then P := 3;
  end;
  Result := P;
end;

function EnumCaseRangeFire(K: TKind): Integer;
var
  P: Integer;
begin
  case K of
    kA..kB: P := 1;
    kC: P := 3;
  end;
  Result := P;
end;

function EnumCaseGapFire(K: TGapKind): Integer;
var
  P: Integer;
begin
  case K of
    gA: P := 1;
    gB: P := 2;
  end;
  Result := P;
end;

const
  Wide: array[0..5] of Integer = (0, 1, 2, 3, 4, 5);

function LoopFillOtherRangeFire(L: TList): Integer;
var
  Items: array[0..3] of TObject;
  I: Integer;
begin
  Result := 0;
  for I := 0 to High(Wide) - 3 do
    Items[I] := L[I];
  if Items[0] <> nil then
    Result := 1;
end;

function LoopFillShadowFire(L: TList): Integer;
var
  Cols: TArray<string>;
  Items: array[0..3] of TObject;
  I: Integer;
begin
  Result := 0;
  Cols := nil;
  for I := 0 to High(Cols) do
    Items[I] := L[I];
  if Items[0] <> nil then
    Result := 1;
end;

end.
