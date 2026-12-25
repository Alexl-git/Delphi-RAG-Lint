unit FetchUse;

{ Fixture for side-effect-in-short-circuit: a Boolean function that answers through an out parameter. A line marked FIRE
  must report; a line marked NEAR-MISS must not. }

interface

uses
  LibStore;

function Judge(const AItems: TArray<string>; AStore: TLibStore; AReady: Boolean): Integer;

implementation

function LongestOf(const AItems: TArray<string>; out ALongest: Integer): Boolean;
begin
  ALongest:= 0;
  for var S: string in AItems do
    if Length(S) > ALongest then ALongest:= Length(S);
  Result:= ALongest > 0;
end;

function NewStore: TLibStore;
begin
  Result:= TLibStore.Create;
end;

function SizeOfNew(const AItems: TArray<string>; out ASize: Integer): Boolean;
begin
  ASize:= 0;
  var LStore: TLibStore:= NewStore();
  try
    for var S: string in AItems do ASize:= ASize + Length(S) + LStore.Size;
  finally
    LStore.Free;
  end;
  Result:= ASize > 0;
end;

function AddSizes(const AItems: TArray<string>; var ATotal: Integer): Boolean;
begin
  var LStore: TLibStore:= NewStore();
  try
    for var S: string in AItems do ATotal:= ATotal + Length(S) + LStore.Size;
  finally
    LStore.Free;
  end;
  Result:= ATotal > 0;
end;

function SizeAndDrop(const AItems: TArray<string>; AStore: TLibStore; out ASize: Integer): Boolean;
begin
  ASize:= AStore.Size + Length(AItems);
  AStore.Free;
  Result:= ASize > 0;
end;

function PurgeAll(const AItems: TArray<string>; AStore: TLibStore; out ACount: Integer): Boolean;
begin
  ACount:= 0;
  for var S: string in AItems do ACount:= ACount + AStore.Purge(S);
  Result:= ACount > 0;
end;

function Judge(const AItems: TArray<string>; AStore: TLibStore; AReady: Boolean): Integer;
var
  N: Integer;
begin
  Result:= 0;
  if AReady and LongestOf(AItems, N) then Result:= N;  // NEAR-MISS: only fetches a value
  if AReady and SizeOfNew(AItems, N) then Result:= N;  // NEAR-MISS: frees only the store it made
  if AReady and AddSizes(AItems, N) then Result:= N;  // FIRE side-effect-in-short-circuit
  if AReady and SizeAndDrop(AItems, AStore, N) then Result:= N;  // FIRE side-effect-in-short-circuit
  if AReady and PurgeAll(AItems, AStore, N) then Result:= N;  // FIRE side-effect-in-short-circuit
end;

end.
