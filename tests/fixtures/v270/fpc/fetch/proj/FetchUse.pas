unit FetchUse;

{ Fixture for side-effect-in-short-circuit: a Boolean function that answers through an out parameter. A line marked FIRE
  must report; a line marked NEAR-MISS must not. }

interface

uses
  LibStore;

function Judge(const AItems: TArray<string>; AStore: TLibStore; AReady: Boolean): Integer;

implementation

uses
  System.Generics.Collections;

var
  GSeen: TDictionary<string, Integer>;

function LongestTold(const AItems: TArray<string>; out ALongest: Integer): Boolean;
begin
  ALongest:= 0;
  for var S: string in AItems do
    if Length(S) > ALongest then ALongest:= Length(S);
  Writeln('longest: ', ALongest);
  Result:= ALongest > 0;
end;

function LongestNoted(const AItems: TArray<string>; out ALongest: Integer): Boolean;
begin
  ALongest:= 0;
  for var S: string in AItems do
  begin
    if Length(S) > ALongest then ALongest:= Length(S);
    GSeen.AddOrSetValue(S, ALongest);
  end;
  Result:= ALongest > 0;
end;

procedure NoteIt(const AName: string; ASize: Integer);
begin
  GSeen.AddOrSetValue(AName, ASize);
end;

function LongestLogged(const AItems: TArray<string>; out ALongest: Integer): Boolean;
begin
  ALongest:= 0;
  for var S: string in AItems do
    if Length(S) > ALongest then ALongest:= Length(S);
  NoteIt('longest', ALongest);
  Result:= ALongest > 0;
end;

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
  N, Hits: Integer;
  Names: TList<string>;

  function Counted(out ALongest: Integer): Boolean;
  begin
    ALongest:= 0;
    for var S: string in AItems do
      if Length(S) > ALongest then
      begin
        ALongest:= Length(S);
        Hits:= Hits + 1;
      end;
    Result:= ALongest > 0;
  end;

  function Listed(out ALongest: Integer): Boolean;
  begin
    ALongest:= 0;
    for var S: string in AItems do
    begin
      if Length(S) > ALongest then ALongest:= Length(S);
      Names.Add(S);
    end;
    Result:= ALongest > 0;
  end;

begin
  Result:= 0;
  Hits:= 0;
  Names:= nil;
  if AReady and LongestTold(AItems, N) then Result:= N;  // FIRE side-effect-in-short-circuit
  if AReady and LongestNoted(AItems, N) then Result:= N;  // FIRE side-effect-in-short-circuit
  if AReady and Counted(N) then Result:= N + Hits;  // not reported, by 2.6.0 neither: the index holds no fact about the captured Hits
  if AReady and LongestLogged(AItems, N) then Result:= N;  // FIRE side-effect-in-short-circuit
  if AReady and Listed(N) then Result:= N;  // FIRE side-effect-in-short-circuit
  if AReady and LongestOf(AItems, N) then Result:= N;  // NEAR-MISS: only fetches a value
  if AReady and SizeOfNew(AItems, N) then Result:= N;  // NEAR-MISS: frees only the store it made
  if AReady and AddSizes(AItems, N) then Result:= N;  // FIRE side-effect-in-short-circuit
  if AReady and SizeAndDrop(AItems, AStore, N) then Result:= N;  // FIRE side-effect-in-short-circuit
  if AReady and PurgeAll(AItems, AStore, N) then Result:= N;  // FIRE side-effect-in-short-circuit
end;

end.
