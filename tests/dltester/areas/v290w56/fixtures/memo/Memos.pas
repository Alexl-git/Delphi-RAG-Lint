unit Memos;
interface
uses System.Generics.Collections;
type
  TKey = record
    Part: array[0..1] of Integer;
  end;
  TNames = class
  private
    FMap: TDictionary<Integer, string>;
    FSeen: TDictionary<Integer, Boolean>;
    FHits: Integer;
    FByKey: TDictionary<TKey, string>;
    function Look(AId: Integer): string;
  public
    function PExit(AId: Integer): string;
    function PAddFirst(AId: Integer): string;
    function PElse(AId: Integer): string;
    function PHitFirst(AId: Integer): string;
    function PItems(AId: Integer): string;
    function PIndex(AId: Integer): string;
    function PCaller(AId: Integer): string;
    function WBump(AId: Integer): string;
    function WKey(AId: Integer): string;
    function WKeyMoves(AId: Integer): string;
    function WOther(AId: Integer): string;
    function WSeen(AId: Integer): Boolean;
    function WNoRead(AId: Integer): string;
    function WAfterHit(AId: Integer): string;
    function WStoredElse(AId: Integer): string;
    function WAlso(AId: Integer): string;
    procedure WRegister(AId: Integer);
    function WKeyPart(AKey: TKey): string;
  end;
implementation
function TNames.Look(AId: Integer): string;
begin
  Result:= 'x';
end;
function TNames.PExit(AId: Integer): string;
begin
  if FMap.ContainsKey(AId) then Exit(FMap[AId]);
  Result:= Look(AId);
  FMap.Add(AId, Result);
end;
function TNames.PAddFirst(AId: Integer): string;
begin
  if not FMap.ContainsKey(AId) then FMap.Add(AId, Look(AId));
  Result:= FMap[AId];
end;
function TNames.PElse(AId: Integer): string;
begin
  if not FMap.ContainsKey(AId) then
  begin
    Result:= Look(AId);
    FMap.Add(AId, Result);
  end
  else
    Result:= FMap[AId];
end;
function TNames.PHitFirst(AId: Integer): string;
begin
  if FMap.ContainsKey(AId) then
    Result:= FMap[AId]
  else
  begin
    Result:= Look(AId);
    FMap.AddOrSetValue(AId, Result);
  end;
end;
function TNames.PItems(AId: Integer): string;
begin
  if Self.FMap.ContainsKey(AId) then Exit(Self.FMap.Items[AId]);
  Result:= Look(AId);
  Self.FMap.Add(AId, Result);
end;
function TNames.PIndex(AId: Integer): string;
begin
  if not FMap.ContainsKey(AId) then FMap[AId]:= Look(AId);
  Result:= FMap[AId];
end;
function TNames.PCaller(AId: Integer): string;
begin
  Result:= PExit(AId);
end;
function TNames.WBump(AId: Integer): string;
begin
  if not FMap.ContainsKey(AId) then FMap.Add(AId, '');
  FMap[AId]:= FMap[AId] + 'x';
  Result:= FMap[AId];
end;
function TNames.WKey(AId: Integer): string;
begin
  if not FMap.ContainsKey(AId) then FMap.Add(AId + 1, Look(AId));
  Result:= FMap[AId];
end;
function TNames.WKeyMoves(AId: Integer): string;
begin
  if not FMap.ContainsKey(AId) then
  begin
    Inc(AId);
    FMap.Add(AId, Look(AId));
  end;
  Result:= FMap[AId];
end;
function TNames.WKeyPart(AKey: TKey): string;
begin
  if not FByKey.ContainsKey(AKey) then
  begin
    AKey.Part[0]:= 7;
    FByKey.Add(AKey, Look(7));
  end;
  Result:= FByKey[AKey];
end;
function TNames.WOther(AId: Integer): string;
begin
  if FMap.ContainsKey(AId) then Exit(FMap[AId]);
  FMap.Add(AId, 'seen');
  Result:= Look(AId);
end;
function TNames.WSeen(AId: Integer): Boolean;
begin
  Result:= not FSeen.ContainsKey(AId);
  if Result then FSeen.Add(AId, True);
end;
function TNames.WNoRead(AId: Integer): string;
begin
  Result:= '';
  if not FMap.ContainsKey(AId) then
  begin
    Result:= Look(AId);
    FMap.Add(AId, Result);
  end;
end;
function TNames.WAfterHit(AId: Integer): string;
begin
  if FMap.ContainsKey(AId) then Result:= FMap[AId];
  Result:= Look(AId);
  FMap.AddOrSetValue(AId, Result);
end;
function TNames.WStoredElse(AId: Integer): string;
begin
  if FMap.ContainsKey(AId) then
    Result:= FMap[AId]
  else
    Result:= Look(AId);
  FMap.AddOrSetValue(AId, Result);
end;
function TNames.WAlso(AId: Integer): string;
begin
  if FMap.ContainsKey(AId) then Exit(FMap[AId]);
  Result:= Look(AId);
  FMap.Add(AId, Result);
  FHits:= FHits + 1;
end;
procedure TNames.WRegister(AId: Integer);
begin
  if not FMap.ContainsKey(AId) then FMap.Add(AId, 'x');
end;
end.
