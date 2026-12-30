unit uChecks;

interface

uses
  System.SysUtils, System.Classes;

type
  TNumbers = array of Integer;

  TChecks = class
  private
    FList: TList;
    FItems: array of Integer;
    FNumbers: TNumbers;
    FCount: Integer;
    function GetItem(Index: Integer): Pointer;
    function GetValue(Index: Integer): Integer;
    function GetNumber(Index: Integer): Integer;
    function GetOwn(Index: Integer): Integer;
    function GetRight(Index: Integer): Pointer;
    procedure InsertAt(Index, Value: Integer);
  end;

implementation

function TChecks.GetItem(Index: Integer): Pointer;
begin
  if (Index < 0) or (Index > FList.Count) then // HIT
    raise ERangeError.Create('index');
  Result := FList[Index];
end;

function TChecks.GetValue(Index: Integer): Integer;
begin
  Result := 0;
  if (Index >= 0) and (Index <= Length(FItems)) then // HIT
    Result := FItems[Index];
end;

function TChecks.GetNumber(Index: Integer): Integer;
begin
  if Index > Length(FNumbers) then // HIT
    Result := 0
  else
    Result := FNumbers[Index];
end;

function TChecks.GetOwn(Index: Integer): Integer;
begin
  if (Index < 0) or (Index > FCount) then // HIT
    raise ERangeError.Create('index');
  Result := FItems[Index];
end;

function LocalList(L: TStrings; I: Integer): string;
begin
  Result := '';
  if L.Count >= I then // HIT
    Result := L[I];
end;

function InOneCondition(L: TStrings; I: Integer): Boolean;
begin
  Result := (I <= L.Count) and (L[I] <> ''); // HIT
end;

{ the right bounds }
function TChecks.GetRight(Index: Integer): Pointer;
begin
  if (Index < 0) or (Index >= FList.Count) then
    raise ERangeError.Create('index');
  Result := FList[Index];
end;

{ the count is a valid place to insert at }
procedure TChecks.InsertAt(Index, Value: Integer);
begin
  if (Index < 0) or (Index > FCount) then
    raise ERangeError.Create('index');
  SetLength(FItems, FCount + 1);
  Inc(FCount);
  FItems[Index] := Value;
end;

{ counted from 1 }
function FromOne(L: TStrings; I: Integer): string;
begin
  if (I < 1) or (I > L.Count) then
    raise ERangeError.Create('index');
  Result := L[I - 1];
end;

{ a text is counted from 1 }
function OfText(const S: string; I: Integer): Char;
begin
  Result := #0;
  if I <= Length(S) then
    Result := S[I];
end;

{ the count has its own branch }
function TestedAgain(L: TStrings; I: Integer): string;
begin
  Result := '';
  if I > L.Count then
    Exit;
  if I = L.Count then
    Exit('end');
  Result := L[I];
end;

{ the entry is there by then }
function AddedFirst(L: TStrings; I: Integer): string;
begin
  Result := '';
  if I > L.Count then
    Exit;
  L.Add('');
  Result := L[I];
end;

end.