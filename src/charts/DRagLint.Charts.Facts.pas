unit DRagLint.Charts.Facts;

(* The facts packet of a chart (`dl-chart-facts/2`, spec docs\superpowers\specs\2026-12-21-ai-chart-description-design.md
  section 3), written as facts.json into EVERY chart bundle (owner Q8, 2.2 slice 1).

  Pure and deterministic: the packet is built from the chart's own graph.dot (the same text the picture was laid out
  from, so the two cannot drift), the resolved viewer nodes (kind) and the run's question, target, caps and index
  fingerprint. No clock, no machine or user name, no absolute path, no source text, no model: the same chart over the
  same index gives the same bytes.

  /1 carried nodes (id, qname, kind, unit, file, line, hop), edges (from, to, kind, grade) and counts. /2 adds zones
  (the project-relative directories the nodes live in, counts.zones), a node's zone and certainty (resolved | by-name:
  by-name when every edge touching it is a by-name guess) and, on a 'calls' edge, the call site (site: file + line of
  the first call in the caller, from the index; file:line only, never source text). A field a consumer cannot find is
  simply absent, never invented.

  2.9: the packet of `field-journey` also has `events`: the events of the column with side, source of the side, callees and the
  ids of the nodes they rest on. An addition to /2: every other packet keeps its bytes. *)

interface

uses
  DRagLint.Charts.Viewer,
  DRagLint.Charts.Question; // dl:unit DRagLint.Charts.Question accepted -- the events of a chart are part of its result record

const
  /// <summary>The packet's schema id; versioned with its fields and its closed edge-kind list.</summary>
  FACTS_SCHEMA = 'dl-chart-facts/2';
  /// <summary>The bundle file name.</summary>
  FACTS_JSON = 'facts.json';
  /// <summary>Most nodes a packet lists; beyond it the packet keeps the target, then the nearest rows.</summary>
  FACTS_MAX_NODES = 300;
  /// <summary>Default most bytes a packet may take (128 KiB since 2.2, owner 2026-12-21; was 64 KiB); beyond it nodes are dropped, nearest rows kept, and a note says so. Configurable: settings.json aiDescribe.maxFactsBytes, TFactsInput.MaxBytes.</summary>
  FACTS_MAX_BYTES = 131072;

type
  /// <summary>Looks up the call site of one 'calls' edge.</summary>
  /// <param name="pCaller">Qualified name of the caller (the edge's from).</param>
  /// <param name="pCallee">Qualified name of the callee (the edge's to).</param>
  /// <returns>The 1-based line of the first call in the caller's file; 0 = unknown.</returns>
  TFactsSiteOf = reference to function(const pCaller, pCallee: string): Integer;

  /// <summary>What the packet is built from.</summary>
  TFactsInput = record
    /// <summary>The question id (butterfly, who-calls, ...).</summary>
    Question     : string;
    /// <summary>The selection the chart is centred on.</summary>
    Target       : string;
    /// <summary>The engine version string.</summary>
    EngineVersion: string;
    /// <summary>The index's indexer fingerprint (IndexFingerprint); '' = unknown.</summary>
    Fingerprint  : string;
    /// <summary>The project folder, when the question named one; files are written relative to it.</summary>
    ProjectDir   : string;
    /// <summary>The chart's graph.dot text; '' for a chart that was not drawn.</summary>
    DotText      : string;
    /// <summary>--depth of the run.</summary>
    Depth        : Integer;
    /// <summary>--cap of the run.</summary>
    Cap          : Integer;
    /// <summary>The viewer nodes of the chart, resolved against the index (kind).</summary>
    Nodes        : TArray<TViewerNode>;
    /// <summary>The project index to read call-site lines from (opened read-only); '' = no site lines, unless SiteOf is set.</summary>
    DbPath       : string;
    /// <summary>Overrides the DbPath lookup (tests, other sources); nil = use DbPath.</summary>
    SiteOf       : TFactsSiteOf;
    /// <summary>The byte cap of this packet; 0 = FACTS_MAX_BYTES (the aiDescribe.maxFactsBytes setting reaches here through ask).</summary>
    MaxBytes     : Integer;
    /// <summary>True = the packet has an `events` list, also when Events is empty.</summary>
    ListsEvents  : Boolean;
    /// <summary>The events of the column the chart is about.</summary>
    Events       : TArray<TChartEvent>;
    /// <summary>Goes into `notes`; '' = none.</summary>
    EventsNote   : string;
    /// <summary>The dot node an event without a listed handler rests on.</summary>
    EventsAnchor : string;
  end;

/// <summary>Builds the facts packet of one chart.</summary>
/// <param name="pIn">The chart, its run and its index.</param>
/// <returns>The packet as ASCII JSON, LF line ends, one node or edge per line, a final LF.</returns>
/// <remarks>
/// Deterministic; pure unless DbPath names an index (then it reads that index, read-only, for call sites). Node n0 is the target (the first node when the target is not drawn); the others follow in
/// the chart's drawing order and carry their hop (distance from n0, edges taken both ways). Files are relative to
/// the project folder (or, without one, to the folder all the files share) with forward slashes -- never absolute.
/// Over FACTS_MAX_NODES nodes or FACTS_MAX_BYTES bytes the nearest rows are kept and a notes line says what went.
/// Thread-safe.
/// </remarks>
function BuildFactsJson(const pIn: TFactsInput): string;

/// <summary>The SHA-256 of a packet, the way a description labels the facts it rests on.</summary>
/// <param name="pFactsJson">The packet text as BuildFactsJson returns it.</param>
/// <returns>64 lower-case hex digits of the UTF-8 bytes.</returns>
function FactsSha256(const pFactsJson: string): string;

/// <summary>The indexer fingerprint stored in an index.</summary>
/// <param name="pDb">The project index (opened read-only).</param>
/// <returns>schema_meta 'indexer_fingerprint'; '' when the index has none.</returns>
/// <exception cref="Exception">The index cannot be opened.</exception>
function IndexFingerprint(const pDb: string): string;

implementation

uses
  System.SysUtils,
  System.Math, System.Generics.Collections, System.Generics.Defaults, System.Hash, System.NetEncoding,
  System.RegularExpressions, System.StrUtils, FireDAC.Comp.Client, DRagLint.Core.Interfaces, DRagLint.Storage.SQLite,
  DRagLint.Charts.Adapter.Graph;

type
  TFactsNode = record
    Source: Integer;
    Id    : string;
    QName : string;
    Kind  : string;
    UnitN : string;
    AbsFile: string;
    RelFile: string;
    Line  : Integer;
    Hop   : Integer;
    Zone  : string;
    Certainty: string;
  end;

const
  LF = #10;
  RE_FILE_LINE = 'file=([^&]*)&(?:amp;)?line=(\d+)';
  G_FILE = 1;
  G_LINE = 2;
  HEX_WIDTH = 4;
  HOP_UNREACHED = MaxInt;
  KIND_FALLBACK = 'relates';
  GRADE_RESOLVED = 'resolved';
  GRADE_BY_NAME = 'by-name';
  KIND_CALLS = 'calls';
  ZONE_ROOT = '.';
  SQL_SITE_EDGE = 'SELECT MIN(r.start_line) FROM refs r JOIN call_edges ce ON ce.ref_id = r.id ' +
    'JOIN symbols t ON t.id = ce.target_symbol_id JOIN symbols c ON c.id = r.enclosing_symbol_id ' +
    'WHERE c.qualified_name = :c AND t.qualified_name = :t';
  SQL_SITE_NAME = 'SELECT MIN(r.start_line) FROM refs r JOIN symbols c ON c.id = r.enclosing_symbol_id ' +
    'WHERE c.qualified_name = :c AND r.name_text = :n';
  SQL_FINGERPRINT ='SELECT value FROM schema_meta WHERE key = ''indexer_fingerprint''';
  { question id -> the edge kind its arrows mean; every other question draws 'relates' }
  EDGE_KINDS: array[0..14, 0..1] of string = (
    ('who-calls', 'calls'), ('what-it-calls', 'calls'), ('butterfly', 'calls'), ('change-impact', 'calls'),
    ('sequence', 'calls'), ('control-flow', 'calls'), ('who-writes', 'writes'), ('who-reads', 'reads'),
    ('deps', 'uses'), ('consumers', 'uses'), ('hierarchy', 'inherits'), ('class-diagram', 'inherits'),
    ('implementors', 'implements'), ('exception-paths', 'raises'), ('touches-tables', 'reads-table'));

function EdgeKindOf(const pQuestion: string): string;
begin
  Result:= KIND_FALLBACK;
  for var I:= Low(EDGE_KINDS) to High(EDGE_KINDS) do
    if SameText(EDGE_KINDS[I, 0], pQuestion) then
      Exit(EDGE_KINDS[I, 1]);
end;

{ ASCII JSON string: PsJsonString, then every character above #126 as \uXXXX }
function JStr(const pValue: string): string;
begin
  var Raw:= PsJsonString(pValue);
  var SB:= TStringBuilder.Create;
  try
    for var C in Raw do
      if (C > #126) then
        SB.Append('\u').Append(IntToHex(Ord(C), HEX_WIDTH).ToLower)
      else
        SB.Append(C);
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

function Slashed(const pPath: string): string;
begin
  Result:= pPath.Replace('/', '\');
end;

{ the folder every file shares ('' when none), no trailing separator }
function CommonDir(const pFiles: TArray<string>): string;
begin
  Result:= '';
  var First:= True;
  for var F in pFiles do
  begin
    var Dir:= ExcludeTrailingPathDelimiter(ExtractFilePath(Slashed(F)));
    if First then
    begin
      Result:= Dir;
      First:= False;
      Continue;
    end;
    while (Result <> '') and not (SameText(Dir, Result) or StartsText(Result + '\', Dir)) do
    begin
      var Up:= LastDelimiter('\', Result);
      Result:= if Up > 1 then Copy(Result, 1, Up - 1) else '';
    end;
  end;
end;

function UnderDir(const pDir, pFile: string): Boolean;
begin
  Result:= (pDir <> '') and StartsText(IncludeTrailingPathDelimiter(pDir), Slashed(pFile));
end;

function RelativeTo(const pRoot, pFile: string): string;
begin
  var F:= Slashed(pFile);
  Result:= if UnderDir(pRoot, F) then Copy(F, Length(pRoot) + 2, MaxInt) else ExtractFileName(F);
  Result:= Result.Replace('\', '/');
end;

function KindOf(const pNodes: TArray<TViewerNode>; const pQName: string; pLine: Integer): string;
begin
  Result:= '';
  for var N in pNodes do
    if SameText(N.QName, pQName) and (N.Line = pLine) then
      Exit(N.Kind);
  for var N in pNodes do
    if SameText(N.QName, pQName) then
      Exit(N.Kind);
end;

{ the chart's nodes, target first, with hop filled; relative files }
function BuildNodes(const pIn: TFactsInput; const pModel: TGraphModel): TArray<TFactsNode>;
begin
  var Raw: TArray<TFactsNode>:= [];
  var TargetAt:= -1;
  var FileLine:= TRegEx.Create(RE_FILE_LINE);
  for var I:= 0 to High(pModel.Nodes) do
  begin
    var N:= Default(TFactsNode);
    N.Source:= I;
    N.QName:= pModel.Nodes[I].Id;
    var M:= FileLine.Match(pModel.Nodes[I].Href);
    if M.Success then
    begin
      N.AbsFile:= TNetEncoding.URL.Decode(M.Groups[G_FILE].Value);
      N.Line:= StrToIntDef(M.Groups[G_LINE].Value, 0);
      N.UnitN:= ChangeFileExt(ExtractFileName(Slashed(N.AbsFile)), '');
    end;
    N.Kind:= KindOf(pIn.Nodes, N.QName, N.Line);
    N.Hop:= HOP_UNREACHED;
    if (TargetAt < 0) and SameText(N.QName, pIn.Target) then
      TargetAt:= Length(Raw);
    Raw:= Raw + [N];
  end;
  TargetAt:= Max(TargetAt, 0);
  var Files: TArray<string>:= [];
  for var N in Raw do
    if N.AbsFile <> '' then
      Files:= Files + [N.AbsFile];
  var Root:= Slashed(ExcludeTrailingPathDelimiter(pIn.ProjectDir));
  var AllUnder:= Root <> '';
  for var F in Files do
    AllUnder:= AllUnder and UnderDir(Root, F);
  if not AllUnder then
    Root:= CommonDir(Files);
  // target first, the rest in drawing order
  Result:= [];
  if Length(Raw) > 0 then
    Result:= [Raw[TargetAt]];
  for var I:= 0 to High(Raw) do
    if I <> TargetAt then
      Result:= Result + [Raw[I]];
  for var I:= 0 to High(Result) do
  begin
    Result[I].Id:= 'n' + IntToStr(I);
    if Result[I].AbsFile <> '' then
      Result[I].RelFile:= RelativeTo(Root, Result[I].AbsFile);
  end;
end;

{ distance from n0, edges taken both ways }
procedure FillHops(var pNodes: TArray<TFactsNode>; const pModel: TGraphModel; const pNewOf: TDictionary<string, Integer>);
begin
  if Length(pNodes) = 0 then
    Exit;
  pNodes[0].Hop:= 0;
  var Changed:= True;
  while Changed do
  begin
    Changed:= False;
    for var E in pModel.Edges do
    begin
      var A, B: Integer;
      if not (pNewOf.TryGetValue(E.FromId, A) and pNewOf.TryGetValue(E.ToId, B)) then
        Continue;
      if (pNodes[A].Hop <> HOP_UNREACHED) and (pNodes[A].Hop + 1 < pNodes[B].Hop) then
      begin
        pNodes[B].Hop:= pNodes[A].Hop + 1;
        Changed:= True;
      end;
      if (pNodes[B].Hop <> HOP_UNREACHED) and (pNodes[B].Hop + 1 < pNodes[A].Hop) then
      begin
        pNodes[A].Hop:= pNodes[B].Hop + 1;
        Changed:= True;
      end;
    end;
  end;
end;

{ zone = the project-relative directory of the node's file; certainty = by-name when the node has edges and all of them
  are by-name guesses (the target is always resolved) }
procedure FillZonesAndCertainty(var pNodes: TArray<TFactsNode>; const pModel: TGraphModel; const pNewOf: TDictionary<string, Integer>);
begin
  var Solid:= TDictionary<Integer, Boolean>.Create;
  var Any:= TDictionary<Integer, Boolean>.Create;
  try
    for var E in pModel.Edges do
    begin
      var A, B: Integer;
      if not (pNewOf.TryGetValue(E.FromId, A) and pNewOf.TryGetValue(E.ToId, B)) then
        Continue;
      Any.AddOrSetValue(A, True);
      Any.AddOrSetValue(B, True);
      if not E.Dashed then
      begin
        Solid.AddOrSetValue(A, True);
        Solid.AddOrSetValue(B, True);
      end;
    end;
    for var I:= 0 to High(pNodes) do
    begin
      pNodes[I].Certainty:= if (I = 0) or Solid.ContainsKey(I) or not Any.ContainsKey(I) then GRADE_RESOLVED else GRADE_BY_NAME;
      if pNodes[I].RelFile <> '' then
      begin
        var Dir:= ExcludeTrailingPathDelimiter(ExtractFilePath(Slashed(pNodes[I].RelFile)));
        pNodes[I].Zone:= if Dir = '' then ZONE_ROOT else Dir.Replace('\', '/');
      end;
    end;
  finally
    Any.Free;
    Solid.Free;
  end;
end;

{ ["a", "b"] }
function JList(const pItems: TArray<string>): string;
begin
  var Quoted: TArray<string>:= [];
  for var Item in pItems do
    Quoted:= Quoted + [JStr(Item)];
  Result:= '[' + string.Join(', ', Quoted) + ']';
end;

{ the ids of the listed nodes an event rests on: its handlers, else the column }
function NodesOfEvent(const pEvent: TChartEvent; const pAnchor: string; const pNodes: TArray<TFactsNode>;
  const pKept: TDictionary<Integer, Boolean>): TArray<string>;
begin
  Result:= [];
  for var I:= 0 to High(pNodes) do
    for var Spot in pEvent.Handlers do
      if pKept.ContainsKey(I) and (pNodes[I].Line = Spot.Line) and SameText(Slashed(pNodes[I].AbsFile), Slashed(Spot.Path)) and
        not MatchStr(pNodes[I].Id, Result) then
        Result:= Result + [pNodes[I].Id];
  if Result <> nil then
    Exit;
  for var I:= 0 to High(pNodes) do
    if pKept.ContainsKey(I) and (pNodes[I].QName = pAnchor) then
      Exit(TArray<string>.Create(pNodes[I].Id));
end;

{ the `events` block with its line ends; '' for a question that reads no events }
function EventsBlock(const pIn: TFactsInput; const pNodes: TArray<TFactsNode>; const pKept: TDictionary<Integer, Boolean>): string;
begin
  if not pIn.ListsEvents then
    Exit('');
  var Rows: TArray<string>:= [];
  for var Event in pIn.Events do
    Rows:= Rows + [Format('    {"event": %s, "of": %s, "scope": %s, "side": %s, "source": %s, "calls": %s, "nodes": %s}',
      [JStr(Event.Event), JStr(Event.Subject), JStr(Event.Scope), JStr(Event.Side), JStr(Event.Source), JList(Event.Calls),
      JList(NodesOfEvent(Event, pIn.EventsAnchor, pNodes, pKept))])];
  Result:= '  "events": [' + LF + string.Join(',' + LF, Rows) + (if Rows = nil then '' else LF) + '  ],' + LF;
end;

{ the packet with the first pKeep nodes of pOrder (indices into pNodes) listed }
function Render(const pIn: TFactsInput; const pNodes: TArray<TFactsNode>; const pModel: TGraphModel;
  const pNewOf: TDictionary<string, Integer>; const pOrder: TArray<Integer>; pKeep, pMaxBytes: Integer; const pSiteOf: TFactsSiteOf): string;
begin
  var Kept:= TDictionary<Integer, Boolean>.Create;
  var ZoneIds:= TDictionary<string, string>.Create(TStringComparer.Ordinal);
  var ZoneLabels: TArray<string>:= [];
  var SB:= TStringBuilder.Create;
  try
    for var I:= 0 to pKeep - 1 do
      Kept.Add(pOrder[I], True);
    { zones: first appearance over the listed nodes, z1.. }
    for var I:= 0 to pKeep - 1 do
    begin
      var Z:= pNodes[pOrder[I]].Zone;
      if (Z <> '') and not ZoneIds.ContainsKey(Z) then
      begin
        ZoneIds.Add(Z, 'z' + IntToStr(Length(ZoneLabels) + 1));
        ZoneLabels:= ZoneLabels + [Z];
      end;
    end;
    var Kind:= EdgeKindOf(pIn.Question);
    var ShownEdges: TArray<string>:= [];
    for var E in pModel.Edges do
    begin
      var A, B: Integer;
      if pNewOf.TryGetValue(E.FromId, A) and pNewOf.TryGetValue(E.ToId, B) and Kept.ContainsKey(A) and Kept.ContainsKey(B) then
      begin
        var Site:= '';
        if Assigned(pSiteOf) and (Kind = KIND_CALLS) and (pNodes[A].RelFile <> '') then
        begin
          var Ln:= pSiteOf(pNodes[A].QName, pNodes[B].QName);
          if Ln > 0 then
            Site:= ', "site": {"file": ' + JStr(pNodes[A].RelFile) + ', "line": ' + IntToStr(Ln) + '}';
        end;
        ShownEdges:= ShownEdges + ['    {"from": ' + JStr(pNodes[A].Id) + ', "to": ' + JStr(pNodes[B].Id) + ', "kind": ' + JStr(Kind)
          + Site + ', "grade": ' + JStr(if E.Dashed then GRADE_BY_NAME else GRADE_RESOLVED) + '}'];
      end;
    end;
    SB.Append('{').Append(LF);
    SB.Append('  "schema": ').Append(JStr(FACTS_SCHEMA)).Append(',').Append(LF);
    SB.Append('  "question": ').Append(JStr(pIn.Question)).Append(',').Append(LF);
    if Length(pNodes) > 0 then
      SB.Append('  "target": {"id": "n0", "qname": ').Append(JStr(pNodes[0].QName)).Append('},').Append(LF)
    else
      SB.Append('  "target": null,').Append(LF);
    SB.Append('  "engine": ').Append(JStr(pIn.EngineVersion)).Append(',').Append(LF);
    SB.Append('  "index": {"fingerprint": ').Append(JStr(pIn.Fingerprint)).Append(', "stale": false},').Append(LF);
    SB.Append('  "params": {"depth": ').Append(pIn.Depth).Append(', "cap": ').Append(pIn.Cap).Append('},').Append(LF);
    SB.Append('  "counts": {"nodes": ').Append(Length(pNodes)).Append(', "edges": ').Append(Length(pModel.Edges))
      .Append(', "shown": ').Append(pKeep).Append(', "hidden": ').Append(Length(pNodes) - pKeep).Append(', "zones": ').Append(Length(ZoneLabels)).Append('},').Append(LF);
    SB.Append('  "zones": [').Append(LF);
    for var I:= 0 to High(ZoneLabels) do
      SB.Append('    {"id": ').Append(JStr(ZoneIds[ZoneLabels[I]])).Append(', "label": ').Append(JStr(ZoneLabels[I]))
        .Append(', "kind": "directory"}').Append(if I < High(ZoneLabels) then ',' else '').Append(LF);
    SB.Append('  ],').Append(LF);
    SB.Append('  "nodes": [').Append(LF);
    for var I:= 0 to pKeep - 1 do
    begin
      var N:= pNodes[pOrder[I]];
      SB.Append('    {"id": ').Append(JStr(N.Id)).Append(', "qname": ').Append(JStr(N.QName))
        .Append(', "kind": ').Append(JStr(N.Kind)).Append(', "unit": ').Append(JStr(N.UnitN));
      if N.Zone <> '' then
        SB.Append(', "zone": ').Append(JStr(ZoneIds[N.Zone]));
      SB.Append(', "file": ').Append(JStr(N.RelFile)).Append(', "line": ').Append(N.Line);
      if N.Hop <> HOP_UNREACHED then
        SB.Append(', "hop": ').Append(N.Hop);
      SB.Append(', "certainty": ').Append(JStr(N.Certainty)).Append('}').Append(if I < pKeep - 1 then ',' else '').Append(LF);
    end;
    SB.Append('  ],').Append(LF);
    SB.Append('  "edges": [').Append(LF);
    for var I:= 0 to High(ShownEdges) do
      SB.Append(ShownEdges[I]).Append(if I < High(ShownEdges) then ',' else '').Append(LF);
    SB.Append('  ],').Append(LF);
    SB.Append(EventsBlock(pIn, pNodes, Kept));
    var Notes: TArray<string>:= [];
    if pKeep < Length(pNodes) then
      Notes:= Notes + [Format('%d more node(s) not listed (kept %d nearest of %d; caps %d nodes, %d bytes)',
        [Length(pNodes) - pKeep, pKeep, Length(pNodes), FACTS_MAX_NODES, pMaxBytes])];
    if pIn.EventsNote <> '' then
      Notes:= Notes + [pIn.EventsNote];
    SB.Append('  "notes": ').Append(JList(Notes)).Append(',').Append(LF);
    SB.Append('  "refusal": null').Append(LF);
    SB.Append('}').Append(LF);
    Result:= SB.ToString;
  finally
    SB.Free;
    ZoneIds.Free;
    Kept.Free;
  end;
end;

{ call-site lookup over the index: the resolved call edge first, else the first ref of the callee's short name in the caller }
function IndexSiteOf(const pQuery: TFDQuery): TFactsSiteOf;
begin
  Result:=
    function(const pCaller, pCallee: string): Integer
    begin
      pQuery.Close;
      pQuery.SQL.Text:= SQL_SITE_EDGE;
      pQuery.ParamByName('c').AsWideString:= pCaller;
      pQuery.ParamByName('t').AsWideString:= pCallee;
      pQuery.Open;
      Result:= if pQuery.Eof or pQuery.Fields[0].IsNull then 0 else pQuery.Fields[0].AsInteger;
      pQuery.Close;
      if Result > 0 then
        Exit;
      pQuery.SQL.Text:= SQL_SITE_NAME;
      pQuery.ParamByName('c').AsWideString:= pCaller;
      pQuery.ParamByName('n').AsWideString:= Copy(pCallee, LastDelimiter('.', pCallee) + 1, MaxInt);
      pQuery.Open;
      Result:= if pQuery.Eof or pQuery.Fields[0].IsNull then 0 else pQuery.Fields[0].AsInteger;
      pQuery.Close;
    end;
end;

function BuildFactsJson(const pIn: TFactsInput): string;
begin
  var Model:= ParseDot(pIn.DotText);
  var Nodes:= BuildNodes(pIn, Model);
  var NewOf:= TDictionary<string, Integer>.Create(TStringComparer.Ordinal);
  try
    { ParseDot's ids are the identities BuildNodes copied into QName; map them to the packet's order }
    for var I:= 0 to High(Nodes) do
      NewOf.AddOrSetValue(Model.Nodes[Nodes[I].Source].Id, I);
    FillHops(Nodes, Model, NewOf);
    FillZonesAndCertainty(Nodes, Model, NewOf);
    // nearest first, ties by drawing order
    var Order: TArray<Integer>:= [];
    for var I:= 0 to High(Nodes) do
      Order:= Order + [I];
    TArray.Sort<Integer>(Order, TComparer<Integer>.Construct(
      function(const pA, pB: Integer): Integer
      begin
        Result:= CompareValue(Nodes[pA].Hop, Nodes[pB].Hop);
        if Result = 0 then
          Result:= CompareValue(pA, pB);
      end));
    var Keep:= Length(Nodes);
    if Keep > FACTS_MAX_NODES then
      Keep:= FACTS_MAX_NODES;
    var SiteOf:= pIn.SiteOf;
    var Store: ISymbolStore:= nil;
    var Query: TFDQuery:= nil;
    try
      if (not Assigned(SiteOf)) and (pIn.DbPath <> '') then
      begin
        Store:= TSQLiteSymbolStore.CreateReadable(pIn.DbPath, True);
        Query:= TFDQuery.Create(nil);
        Query.Connection:= (Store as TSQLiteSymbolStore).GetConnection;
        SiteOf:= IndexSiteOf(Query);
      end;
      var MaxBytes:= if pIn.MaxBytes > 0 then pIn.MaxBytes else FACTS_MAX_BYTES;
      Result:= Render(pIn, Nodes, Model, NewOf, Order, Keep, MaxBytes, SiteOf);
      while (Length(Result) > MaxBytes) and (Keep > 1) do
      begin
        Keep:= Keep div 2;
        Result:= Render(pIn, Nodes, Model, NewOf, Order, Keep, MaxBytes, SiteOf);
      end;
    finally
      Query.Free;
    end;
  finally
    NewOf.Free;
  end;
end;

function FactsSha256(const pFactsJson: string): string;
begin
  Result:= THashSHA2.GetHashString(pFactsJson).ToLower;
end;

function IndexFingerprint(const pDb: string): string;
begin
  Result:= '';
  var Store: ISymbolStore:= TSQLiteSymbolStore.CreateReadable(pDb, True);
  var Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= (Store as TSQLiteSymbolStore).GetConnection;
    Q.SQL.Text:= SQL_FINGERPRINT;
    Q.Open;
    if not Q.Eof then
      Result:= Q.Fields[0].AsWideString;
  finally
    Q.Free;
  end;
end;

end.
