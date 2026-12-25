unit DRagLint.Query.BorderView;

/// <summary>The branches "Sent by" and "Handled by" of the callers view.</summary>
/// <remarks>The links are those of DRagLint.Query.BorderLinks. Read-only; the thread that owns the stores calls it.</remarks>

interface

uses
  System.JSON,
  DRagLint.Core.Interfaces,
  DRagLint.Core.Model,
  DRagLint.Index.Manifest,
  DRagLint.Index.ProjectGroup,
  DRagLint.Query.GroupCallers;

const
  /// <summary>Places under one constant of a routine at most; the constant itself shows CALL_VIEW_ROWS_MAX.</summary>
  BORDER_VIEW_NESTED_MAX = 20;

/// <summary>Which branches a symbol has.</summary>
/// <param name="pStore">The index that declares it.</param>
/// <param name="pProtocols">The declared protocols.</param>
/// <param name="pSymbol">The symbol of the view.</param>
/// <returns>{sentBy, handledBy}: booleans. A constant has both, a routine that handles a value has "sent by", one that sends has "handled by".
/// nil when it has nothing to do with a protocol. The caller frees it.</returns>
function BorderBranchesOf(const pStore: ISymbolStore; const pProtocols: TArray<TIndexProtocol>; const pSymbol: TSymbol): TJSONObject;

/// <summary>Both branches, from every index of the group.</summary>
/// <param name="pGroup">A group without Error.</param>
/// <param name="pStore">The index that declares the symbol.</param>
/// <param name="pProtocols">The declared protocols.</param>
/// <param name="pSymbol">The symbol of the view.</param>
/// <param name="pOpen">Opens an index; nil = a new read-only store for each.</param>
/// <returns>{sentBy, handledBy}, each {total, rows, notes}. For a constant a row is a place: name (the routine), file, line, how, indexes. For a
/// routine it is a constant with its declaration, `total` and `rows` of places, and `none` with what to say when it has none. notes: what an index
/// could not answer. The caller frees it.</returns>
function BorderViewAnswer(const pGroup: TProjectGroup; const pStore: ISymbolStore; const pProtocols: TArray<TIndexProtocol>;
  const pSymbol: TSymbol; const pOpen: TGroupStoreOpener): TJSONObject;

implementation

uses
  System.SysUtils,
  DRagLint.Query.BorderLinks,
  DRagLint.Query.CallerSites,
  DRagLint.Query.CallView;  // dl:unit DRagLint.Query.CallView accepted -- the branches show as many rows as the other lists of the view

const
  SENT_BY = 'sentBy';
  HANDLED_BY = 'handledBy';
  NONE_TEXTS: array[Boolean] of string = ('no handler in the group', 'nobody in the group sends it');
  SAME_SIDE = 'the same programs send and handle it: which side acts is not proved';

function BorderBranchesOf(const pStore: ISymbolStore; const pProtocols: TArray<TIndexProtocol>; const pSymbol: TSymbol): TJSONObject;
begin
  var Own:= BorderValuesOf(pStore, pProtocols, pSymbol);
  if Own = nil then
    Exit(nil);
  var IsSending:= pSymbol.Kind not in ROUTINE_KINDS;
  var IsHandling:= IsSending;
  for var Protocol in Own do
    for var Value in Protocol.Values do
    begin
      IsSending:= IsSending or (Value.Sent <> nil);
      IsHandling:= IsHandling or (Value.Handled <> nil);
    end;
  Result:= TJSONObject.Create;
  Result.AddPair(SENT_BY, TJSONBool.Create(IsHandling));
  Result.AddPair(HANDLED_BY, TJSONBool.Create(IsSending));
end;

{ The places of both lists; two protocols can name the same constant. }
function JoinPlaces(const pLeft, pRight: TArray<TBorderPlace>): TArray<TBorderPlace>;
begin
  Result:= pLeft;
  for var Place in pRight do
  begin
    var IsKnown:= False;
    for var Other in pLeft do
      IsKnown:= IsKnown or ((Other.Line = Place.Line) and (Other.How = Place.How) and (Other.Through = Place.Through) and SameText(Other.FilePath, Place.FilePath));
    if not IsKnown then
      Result:= Result + [Place];
  end;
end;

function IndexOfValue(const pValues: TArray<TBorderValue>; const pValue: TBorderValue): Integer;
begin
  for Result:= 0 to High(pValues) do
    if SameText(pValues[Result].Name, pValue.Name) and SameText(pValues[Result].FilePath, pValue.FilePath) then
      Exit;
  Result:= -1;
end;

{ Every value once, with the places of all protocols that name it. }
function JoinedValues(const pProtocols: TArray<TBorderProtocol>): TArray<TBorderValue>;
begin
  Result:= nil;
  for var Protocol in pProtocols do
    for var Value in Protocol.Values do
    begin
      var At:= IndexOfValue(Result, Value);
      if At < 0 then
      begin
        Result:= Result + [Value];
        Continue;
      end;
      Result[At].Sent:= JoinPlaces(Result[At].Sent, Value.Sent);
      Result[At].Handled:= JoinPlaces(Result[At].Handled, Value.Handled);
      if Value.State = bsLinked then
        Result[At].State:= bsLinked;
    end;
end;

function PlaceRows(const pPlaces: TArray<TBorderPlace>; pIsSent: Boolean; pMax: Integer): TJSONArray;
begin
  Result:= TJSONArray.Create;
  for var Place in Copy(pPlaces, 0, pMax) do
  begin
    var Row:= TJSONObject.Create;
    Result.AddElement(Row);
    Row.AddPair('name', Place.Routine);
    Row.AddPair('file', Place.FilePath);
    Row.AddPair('line', TJSONNumber.Create(Place.Line));
    Row.AddPair('how', BorderHowText(Place, pIsSent));
    var Names:= TJSONArray.Create;
    Row.AddPair('indexes', Names);
    for var Name in Place.Indexes do
      Names.Add(Name);
  end;
end;

function PlacesOf(const pValue: TBorderValue; pIsSent: Boolean): TArray<TBorderPlace>;
begin
  Result:= if pIsSent then pValue.Sent else pValue.Handled;
end;

{ One branch: the places of the constant itself, or a row for each constant of the routine. }
function BranchJson(const pReport: TBorderReport; const pValues, pOwn: TArray<TBorderValue>; pIsSent, pIsConstant: Boolean): TJSONObject;
begin
  Result:= TJSONObject.Create;
  var Notes:= TJSONArray.Create;
  Result.AddPair('notes', Notes);
  for var Row in pReport.Indexes do
  begin
    var Gap:= BorderGapText(pReport, Row);
    if Gap <> '' then
      Notes.Add(Row.Member.Name + ': ' + Gap);
  end;
  if pIsConstant then
  begin
    var Places: TArray<TBorderPlace>:= nil;
    var State:= bsUnused;
    for var Value in pValues do
    begin
      Places:= PlacesOf(Value, pIsSent);
      State:= Value.State;
    end;
    Result.AddPair('total', TJSONNumber.Create(Length(Places)));
    Result.AddPair('rows', PlaceRows(Places, pIsSent, CALL_VIEW_ROWS_MAX));
    if State = bsSameSide then
      Result.AddPair('remark', SAME_SIDE);
    Exit;
  end;
  var Rows:= TJSONArray.Create;
  for var Own in pOwn do
  begin
    { a routine that handles a value is asked who sends it, and the other way round }
    var At:= if PlacesOf(Own, not pIsSent) = nil then -1 else IndexOfValue(pValues, Own);
    if At < 0 then
      Continue;
    var Places:= PlacesOf(pValues[At], pIsSent);
    var Row:= TJSONObject.Create;
    Rows.AddElement(Row);
    Row.AddPair('name', Own.Name);
    Row.AddPair('file', Own.FilePath);
    Row.AddPair('line', TJSONNumber.Create(Own.Line));
    Row.AddPair('total', TJSONNumber.Create(Length(Places)));
    Row.AddPair('rows', PlaceRows(Places, pIsSent, BORDER_VIEW_NESTED_MAX));
    if Places = nil then
      Row.AddPair('none', NONE_TEXTS[pIsSent])
    else if pValues[At].State = bsSameSide then
      Row.AddPair('remark', SAME_SIDE);
  end;
  Result.AddPair('total', TJSONNumber.Create(Rows.Count));
  Result.AddPair('rows', Rows);
end;

function BorderViewAnswer(const pGroup: TProjectGroup; const pStore: ISymbolStore; const pProtocols: TArray<TIndexProtocol>;
  const pSymbol: TSymbol; const pOpen: TGroupStoreOpener): TJSONObject;
begin
  var Concerned:= BorderValuesOf(pStore, pProtocols, pSymbol);
  var Own:= JoinedValues(Concerned);
  var Names: TArray<string>:= nil;
  for var Value in Own do
    Names:= Names + [Value.Name];
  var Asked: TArray<TIndexProtocol>:= nil;
  for var Protocol in Concerned do
    Asked:= Asked + [Protocol.Protocol];
  var Report:= OpenBorderIndexes(pGroup, pOpen);
  ReadBorderProtocols(Report, Asked, Names);
  var Values:= JoinedValues(Report.Protocols);
  var IsConstant:= pSymbol.Kind not in ROUTINE_KINDS;
  Result:= TJSONObject.Create;
  Result.AddPair(SENT_BY, BranchJson(Report, Values, Own, {pIsSent=}True, IsConstant));
  Result.AddPair(HANDLED_BY, BranchJson(Report, Values, Own, {pIsSent=}False, IsConstant));
end;

end.