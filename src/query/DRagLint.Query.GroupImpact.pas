unit DRagLint.Query.GroupImpact;

/// <summary>What a change to a symbol reaches in every project of a group, level by level.</summary>
/// <remarks>Each project's index is walked by itself: a caller that is compiled into two projects has its callers in both, so nothing is
/// lost between them. The levels are then put together, and a routine that two indexes hold counts once, on the nearest level. Unlike
/// `impact` over one index the walk also goes through interfaces, address-of sites and form events, as the callers view does.</remarks>

interface

uses
  System.JSON,
  DRagLint.Index.ProjectGroup,
  DRagLint.Query.GroupCallers;

type
  /// <summary>One routine that is reached.</summary>
  TGroupImpactRow = record
    /// <summary>Full name; the form's name for a form event, the file's for code outside every routine.</summary>
    Name: string;
    /// <summary>Its source file, full path.</summary>
    FilePath: string;
    /// <summary>1-based line of the first place that leads on.</summary>
    Line: Integer;
    /// <summary>The indexes that hold it.</summary>
    Indexes: TArray<string>;
  end;

  /// <summary>The routines that are this many calls away.</summary>
  TGroupImpactLevel = record
    /// <summary>1 = the callers.</summary>
    Depth: Integer;
    /// <summary>In file order.</summary>
    Rows: TArray<TGroupImpactRow>;
    /// <summary>Counts the source files of the rows.</summary>
    /// <returns>Files, each once.</returns>
    function FileCount: Integer;
  end;

  /// <summary>The answer.</summary>
  TGroupImpactReport = record
    /// <summary>The symbol, its indexes and its direct callers.</summary>
    Callers: TGroupCallersReport;
    /// <summary>The levels that have a row, from 1.</summary>
    Levels: TArray<TGroupImpactLevel>;
  end;

/// <summary>Walks the callers of a symbol in every index of a group.</summary>
/// <param name="pGroup">From ResolveProjectGroup; Error must be empty.</param>
/// <param name="pQuestion">What is asked.</param>
/// <param name="pDepth">Levels to walk, at least 1.</param>
/// <param name="pOpen">Opens an index for reading; nil opens it here.</param>
/// <returns>The report; Callers.IsComplete is false when an index could not answer in full.</returns>
function BuildGroupImpact(const pGroup: TProjectGroup; const pQuestion: TGroupQuestion; pDepth: Integer; const pOpen: TGroupStoreOpener): TGroupImpactReport;

/// <summary>The answer as JSON.</summary>
/// <param name="pReport">From BuildGroupImpact.</param>
/// <returns>GroupCallersToJson without the callers of each target, and levels[{depth, callers, units, rows[{name, file, line,
/// indexes}]}]. The caller frees it.</returns>
function GroupImpactToJson(const pReport: TGroupImpactReport): TJSONObject;

/// <summary>The answer as text: routines and files for each level, and each index with what it could not say.</summary>
/// <param name="pReport">From BuildGroupImpact.</param>
/// <returns>Lines, each with a line end.</returns>
function GroupImpactToText(const pReport: TGroupImpactReport): string;

implementation

uses
  System.SysUtils,
  System.Math,
  System.StrUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  DRagLint.Query.CallerSites;  // dl:unit DRagLint.Query.CallerSites accepted -- the words for how a place uses a symbol are declared once, with the reader of the places

type
  { One walk over all indexes, level by level. }
  TGroupWalk = class
  strict private
    FCallsOnly: Boolean;
    { routine -> its place in FRows, with the nearest level that reaches it }
    FRowByKey: TDictionary<string, Integer>;
    FRows: TList<TPair<Integer, TGroupImpactRow>>;
    FSeen: TDictionary<string, Boolean>;
    procedure Place(pDepth: Integer; const pIndex, pKey: string; const pRow: TGroupImpactRow);
    function StepUp(const pRow: TGroupIndexRow; const pFrom: TArray<Int64>; pDepth: Integer): TArray<Int64>;
    function Reach(const pRow: TGroupIndexRow; pDepth: Integer; const pSite: TCallerSite): Boolean;
  public
    constructor Create(pCallsOnly: Boolean);
    destructor Destroy; override;
    procedure Walk(const pReport: TGroupCallersReport; pDepth: Integer);
    function Levels: TArray<TGroupImpactLevel>;
  end;

constructor TGroupWalk.Create(pCallsOnly: Boolean);
begin
  inherited Create;
  FCallsOnly:= pCallsOnly;
  FRowByKey:= TDictionary<string, Integer>.Create;
  FRows:= TList<TPair<Integer, TGroupImpactRow>>.Create;
  FSeen:= TDictionary<string, Boolean>.Create;
end;

destructor TGroupWalk.Destroy;
begin
  FSeen.Free;
  FRows.Free;
  FRowByKey.Free;
  inherited;
end;

procedure TGroupWalk.Place(pDepth: Integer; const pIndex, pKey: string; const pRow: TGroupImpactRow);
begin
  var At: Integer;
  if not FRowByKey.TryGetValue(pKey, At) then
  begin
    At:= FRows.Add(TPair<Integer, TGroupImpactRow>.Create(pDepth, pRow));
    FRowByKey.Add(pKey, At);
  end;
  var Pair:= FRows[At];
  Pair.Key:= Min(Pair.Key, pDepth);
  if not MatchText(pIndex, Pair.Value.Indexes) then
    Pair.Value.Indexes:= Pair.Value.Indexes + [pIndex];
  FRows[At]:= Pair;
end;

{ Notes the routine of a site; False when this index has been there. }
function TGroupWalk.Reach(const pRow: TGroupIndexRow; pDepth: Integer; const pSite: TCallerSite): Boolean;
begin
  var Row:= Default(TGroupImpactRow);
  Row.Name:= pSite.Caller;
  Row.FilePath:= ExpandFileName(pSite.FilePath);
  Row.Line:= pSite.Line;
  var Key:= (Row.FilePath + '|' + Row.Name).ToLower;
  if pSite.EnclosingId > 0 then
    Key:= Key + '|' + pRow.Store.GetSymbolById(pSite.EnclosingId).Signature.ToLower;
  Result:= FSeen.TryAdd(pRow.Member.DbPath + '|' + Key, True);
  if Result then
    Place(pDepth, pRow.Member.Name, Key, Row);
end;

function TGroupWalk.StepUp(const pRow: TGroupIndexRow; const pFrom: TArray<Int64>; pDepth: Integer): TArray<Int64>;
begin
  var Next:= TList<Int64>.Create;
  try
    for var Id in pFrom do
    begin
      var Symbol:= pRow.Store.GetSymbolById(Id);
      if Symbol.Kind not in ROUTINE_KINDS then
        Continue;
      for var Site in CallerSitesOf(pRow.Store, Symbol) do
        if not (FCallsOnly and MatchStr(Site.How, [HOW_ADDRESS, HOW_EVENT])) and Reach(pRow, pDepth, Site) and (Site.EnclosingId > 0) then
          Next.Add(Site.EnclosingId);
    end;
    Result:= Next.ToArray;
  finally
    Next.Free;
  end;
end;

procedure TGroupWalk.Walk(const pReport: TGroupCallersReport; pDepth: Integer);
begin
  for var Row in pReport.Indexes do
  begin
    if Row.Store = nil then
      Continue;
    { a routine that calls itself is no caller to retest }
    for var Id in Row.TargetIds do
    begin
      var Symbol:= Row.Store.GetSymbolById(Id);
      FSeen.TryAdd(Row.Member.DbPath + '|' + (ExpandFileName(Row.Store.GetFilePath(Symbol.FileId)) + '|' + Symbol.QualifiedName + '|' + Symbol.Signature).ToLower, True);
    end;
    var From: TArray<Int64>:= nil;
    for var Site in Row.Sites do
      if Reach(Row, 1, Site) and (Site.EnclosingId > 0) then
        From:= From + [Site.EnclosingId];
    for var Depth:= 2 to pDepth do
    begin
      if From = nil then
        Break;
      From:= StepUp(Row, From, Depth);
    end;
  end;
end;

function TGroupWalk.Levels: TArray<TGroupImpactLevel>;
begin
  Result:= nil;
  { one index may reach a routine sooner than the index asked before it }
  FRows.Sort(TComparer<TPair<Integer, TGroupImpactRow>>.Construct(
    function(const pLeft, pRight: TPair<Integer, TGroupImpactRow>): Integer
    begin
      Result:= pLeft.Key - pRight.Key;
      if Result = 0 then
        Result:= CompareText(pLeft.Value.FilePath, pRight.Value.FilePath);
      if Result = 0 then
        Result:= pLeft.Value.Line - pRight.Value.Line;
      if Result = 0 then
        Result:= CompareText(pLeft.Value.Name, pRight.Value.Name);
    end));
  for var Pair in FRows do
  begin
    if (Result = nil) or (Result[High(Result)].Depth <> Pair.Key) then
    begin
      var Level:= Default(TGroupImpactLevel);
      Level.Depth:= Pair.Key;
      Result:= Result + [Level];
    end;
    Result[High(Result)].Rows:= Result[High(Result)].Rows + [Pair.Value];
  end;
end;

function TGroupImpactLevel.FileCount: Integer;
begin
  var Files:= TDictionary<string, Boolean>.Create;
  try
    for var Row in Rows do
      Files.AddOrSetValue(Row.FilePath.ToLower, True);
    Result:= Files.Count;
  finally
    Files.Free;
  end;
end;

function BuildGroupImpact(const pGroup: TProjectGroup; const pQuestion: TGroupQuestion; pDepth: Integer; const pOpen: TGroupStoreOpener): TGroupImpactReport;
begin
  Result.Callers:= BuildGroupCallers(pGroup, pQuestion, pOpen);
  var Walk:= TGroupWalk.Create(pQuestion.CallsOnly);
  try
    Walk.Walk(Result.Callers, pDepth);
    Result.Levels:= Walk.Levels;
  finally
    Walk.Free;
  end;
end;

function GroupImpactToJson(const pReport: TGroupImpactReport): TJSONObject;
begin
  Result:= GroupCallersToJson(pReport.Callers);
  for var Target in Result.GetValue<TJSONArray>('targets') do
    TJSONObject(Target).RemovePair('callers').Free;
  var Levels:= TJSONArray.Create;
  Result.AddPair('levels', Levels);
  for var Level in pReport.Levels do
  begin
    var Json:= TJSONObject.Create;
    Levels.AddElement(Json);
    Json.AddPair('depth', TJSONNumber.Create(Level.Depth));
    Json.AddPair('callers', TJSONNumber.Create(Length(Level.Rows)));
    Json.AddPair('units', TJSONNumber.Create(Level.FileCount));
    var Rows:= TJSONArray.Create;
    Json.AddPair('rows', Rows);
    for var Row in Level.Rows do
    begin
      var Item:= TJSONObject.Create;
      Rows.AddElement(Item);
      Item.AddPair('name', Row.Name);
      Item.AddPair('file', Row.FilePath);
      Item.AddPair('line', TJSONNumber.Create(Row.Line));
      var Names:= TJSONArray.Create;
      Item.AddPair('indexes', Names);
      for var Name in Row.Indexes do
        Names.Add(Name);
    end;
  end;
end;

function GroupImpactToText(const pReport: TGroupImpactReport): string;
begin
  var Text:= TStringBuilder.Create;
  try
    Text.Append(GroupTargetsToText(pReport.Callers, False));
    for var Level in pReport.Levels do
      Text.AppendLine(Format('  Depth %d:  %d callers in %d files', [Level.Depth, Length(Level.Rows), Level.FileCount]));
    if pReport.Levels = nil then
      Text.AppendLine('  (no callers)');
    Text.Append(GroupIndexesToText(pReport.Callers));
    Result:= Text.ToString;
  finally
    Text.Free;
  end;
end;

end.
