unit DRagLint.CodeMap.Index;

{ drag-lint 2.9 -- what the index says about a code map: which symbol a name means, the links between the nodes, the
  neighbours of a symbol, and the nearest names of one that is gone. Read-only.

  Only links the index resolved are used: call_edges, indirect_edges, type_ancestors and unit_uses rows with a target, and refs
  bound to a symbol. A call the index could not tie to a routine is not shown and not guessed from its name.

  A node stands for itself and for what it owns: a call from a method belongs to the method when that is on the map, else to its
  class, else to its unit. }

interface

uses
  System.Generics.Collections,
  DRagLint.Charts.Index,
  DRagLint.CodeMap.Model,
  DRagLint.Core.Interfaces,
  DRagLint.Query.Flow;

type
  /// <summary>What a link says: its first node ... its second node.</summary>
  TCodeMapRelation = (cmrContains, cmrInherits, cmrUses, cmrCalls, cmrHands, cmrReads, cmrWrites, cmrStarts);

  /// <summary>What `related` looks for.</summary>
  TCodeMapKin = (cmkCallers, cmkCallees, cmkUses, cmkUsedBy, cmkAncestors, cmkDescendants, cmkFields);

  /// <summary>Whether a node of a map still means one thing in the index.</summary>
  TCodeMapState = (cmsOk, cmsMissing, cmsAmbiguous);

  /// <summary>One symbol, or several that share their name and their parameter types.</summary>
  TCodeMapTarget = record
    /// <summary>The name a map stores: qualified, with the parameter types when the routine is overloaded.</summary>
    Name: string;
    /// <summary>The kind, as the index calls it.</summary>
    Kind: string;
    /// <summary>The rows of the index.</summary>
    Ids: TArray<Integer>;
    /// <summary>The declaring file, relative to the project folder, with '/'; the name alone for a file in another top folder.</summary>
    FilePath: string;
    /// <summary>The full path of that file on this machine; never on a page that is passed on.</summary>
    FullPath: string;
    /// <summary>The line of the declaration.</summary>
    Line: Integer;
    /// <summary>1, or how many declarations share the name (copies of a unit, two $IFDEF branches).</summary>
    Places: Integer;
  end;

  /// <summary>One symbol `related` found.</summary>
  TCodeMapCandidate = record
    /// <summary>The symbol.</summary>
    Target: TCodeMapTarget;
    /// <summary>What ties it to the symbol asked about.</summary>
    Relation: TCodeMapRelation;
    /// <summary>The number of places; for an ancestor or a descendant the number of steps.</summary>
    Count: Integer;
    /// <summary>False when the index marks every place as one of several possible targets.</summary>
    Certain: Boolean;
  end;

  /// <summary>One node as the index has it now.</summary>
  TCodeMapSpot = record
    /// <summary>The entry of the map.</summary>
    Node: TCodeMapNode;
    /// <summary>Whether it was found.</summary>
    State: TCodeMapState;
    /// <summary>The symbol; empty unless State is cmsOk.</summary>
    Target: TCodeMapTarget;
    /// <summary>Names to use instead: the nearest ones, or the overloads to choose from; empty when State is cmsOk.</summary>
    Instead: TArray<string>;
  end;

  /// <summary>One link between two nodes.</summary>
  TCodeMapLink = record
    /// <summary>Position of the first node in TCodeMapPicture.Spots.</summary>
    FromSpot: Integer;
    /// <summary>Position of the second node; never FromSpot.</summary>
    ToSpot: Integer;
    /// <summary>What it says.</summary>
    Relation: TCodeMapRelation;
    /// <summary>The number of places in the source.</summary>
    Count: Integer;
    /// <summary>False when no place is certain.</summary>
    Certain: Boolean;
  end;

  /// <summary>A map with what the index says about it.</summary>
  TCodeMapPicture = record
    /// <summary>The name of the map.</summary>
    Name: string;
    /// <summary>The note on the map.</summary>
    Note: string;
    /// <summary>The nodes, in the order of the map.</summary>
    Spots: TArray<TCodeMapSpot>;
    /// <summary>The links by first node, second node and relation.</summary>
    Links: TArray<TCodeMapLink>;
    /// <summary>How many nodes are not found or not clear.</summary>
    /// <returns>The number.</returns>
    function Broken: Integer;
  end;

const
  /// <summary>The words of the relations, as every output writes them.</summary>
  CODE_MAP_RELATIONS: array[TCodeMapRelation] of string = ('contains', 'inherits', 'uses', 'calls', 'hands over', 'reads', 'writes', 'triggers');
  /// <summary>The words of --kind.</summary>
  CODE_MAP_KINS: array[TCodeMapKin] of string = ('callers', 'callees', 'uses', 'used-by', 'ancestors', 'descendants', 'fields');
  /// <summary>The words of the states.</summary>
  CODE_MAP_STATES: array[TCodeMapState] of string = ('ok', 'missing', 'ambiguous');

type
  /// <summary>One open index, asked about maps.</summary>
  /// <remarks>Read-only. Not thread-safe.</remarks>
  TCodeMapIndex = class  // dl:ok high-response@3a5e -- the one place that turns index rows into nodes and links; split by question inside the class
  strict private
    type
      { packed: the dictionary compares the bytes, so there must be none without a value }
      TLinkKey = packed record
        FromSpot, ToSpot: Integer;
        Relation: TCodeMapRelation;
      end;
      TDecl = record
        Id, First, Last: Integer;
      end;
    var
      FIndex: TChartsIndex;
      FRoot: string;
      FById: TDictionary<Integer, TCodeMapTarget>;
      FDecls: TDictionary<Integer, TArray<TDecl>>;
      FLinks: TDictionary<TLinkKey, TCodeMapLink>;
      FOutside: TArray<string>;
      FDb: string;
      FStore: ISymbolStore;
      FFlow: TFlowGraph;       // made for the first question about run-time links
    function StartedBy(const pIds: TArray<Integer>): TObjectList<TFlowRoutine>;
    procedure TieStarts(const pOwner: TDictionary<Integer, Integer>);
    procedure AddStarted(var pFound: TArray<TCodeMapCandidate>; const pSubject: TCodeMapTarget; const pOwned: TArray<Integer>);
    function HandledComponents(const pIds: TArray<Integer>): TArray<string>;
    procedure AddStarters(var pFound: TArray<TCodeMapCandidate>; const pSubject: TCodeMapTarget; const pOwned: TDictionary<Integer, Boolean>);
    function ShortPath(const pPath: string): string;
    function RowsOf(const pWhere: string): TObjectList<TIndexRow>;
    function GroupsOf(const pRows: TObjectList<TIndexRow>): TArray<TCodeMapTarget>;
    function Choose(const pTyped: string; const pRows: TObjectList<TIndexRow>; out pChosen: TCodeMapTarget; out pForms: TArray<string>): TCodeMapState;
    function Find(const pTyped: string; pExact: Boolean; out pChosen: TCodeMapTarget; out pForms: TArray<string>): TCodeMapState;
    function TargetOf(pId: Integer; const pKinds: TArray<string>): TCodeMapTarget;
    function DeclAt(pFile, pLine: Integer): Integer;
    function OwnedIds(const pIds: TArray<Integer>): TArray<Integer>;
    function SourceOf(const pRow: TIndexRow): Integer;
    procedure Tie(const pOwner: TDictionary<Integer, Integer>; pFrom, pTo: Integer; pRelation: TCodeMapRelation; pCertain: Boolean);
    procedure TieRefs(const pOwner: TDictionary<Integer, Integer>; const pExact, pRoots: TArray<Integer>);
    procedure TieIndirect(const pOwner: TDictionary<Integer, Integer>; const pRoots: TArray<Integer>);
    procedure TieTypes(const pOwner: TDictionary<Integer, Integer>; const pExact: TArray<Integer>);
    procedure TieUnits(const pOwner: TDictionary<Integer, Integer>; const pExact: TArray<Integer>);
    procedure TieOwners(const pSpots: TArray<TCodeMapSpot>; const pOwned: TArray<TArray<Integer>>; const pOwner: TDictionary<Integer, Integer>);
    function SortedLinks: TArray<TCodeMapLink>;
    procedure AddCandidate(var pFound: TArray<TCodeMapCandidate>; const pSubject: TCodeMapTarget; pId: Integer; const pKinds: TArray<string>;
      pRelation: TCodeMapRelation; pCertain: Boolean);
    function Calls(const pSubject: TCodeMapTarget; pOutgoing: Boolean): TArray<TCodeMapCandidate>;
    function Users(const pSubject: TCodeMapTarget): TArray<TCodeMapCandidate>;
    function Used(const pSubject: TCodeMapTarget): TArray<TCodeMapCandidate>;
    function UnitUses(const pSubject: TCodeMapTarget; pOutgoing: Boolean): TArray<TCodeMapCandidate>;
    function Family(const pSubject: TCodeMapTarget; pUp: Boolean): TArray<TCodeMapCandidate>;
    function Fields(const pSubject: TCodeMapTarget): TArray<TCodeMapCandidate>;
  public
    /// <summary>Opens the index read-only.</summary>
    /// <param name="pDbPath">Full path of an existing index.</param>
    /// <remarks>The exceptions of the reader pass through, for example for an index of an old schema.</remarks>
    constructor Create(const pDbPath: string);
    /// <summary>Closes the index.</summary>
    destructor Destroy; override;
    /// <summary>The symbol a typed name means.</summary>
    /// <param name="pTyped">A qualified name, its last parts, or the bare name, in any case; for an overload followed by its parameter
    /// types `(Integer, string)` or a line `@42`; for a generic type followed by its parameters `&lt;T&gt;` when a plain one exists.</param>
    /// <returns>The symbol.</returns>
    /// <exception cref="ECodeMapName">Nothing fits (with the nearest names) or several do (with the choices).</exception>
    function Resolve(const pTyped: string): TCodeMapTarget;
    /// <summary>The names in the index that are nearest to one that is gone.</summary>
    /// <param name="pName">The full name.</param>
    /// <returns>At most three: symbols of the same owner, symbols of the same bare name, and for a name without a dot the units; the most
    /// alike first.</returns>
    function Nearest(const pName: string): TArray<string>;
    /// <summary>The neighbours of a symbol.</summary>
    /// <param name="pSubject">The symbol, from Resolve.</param>
    /// <param name="pKin">What to look for.</param>
    /// <returns>The neighbours by name; ancestors and descendants by the number of steps, then by name. The symbol itself and
    /// what it owns are not among them.</returns>
    /// <exception cref="ECodeMap">The question does not fit the kind of the symbol (the ancestors of a routine).</exception>
    /// <remarks>Outside holds the names of ancestors that this index does not hold.</remarks>
    function Related(const pSubject: TCodeMapTarget; pKin: TCodeMapKin): TArray<TCodeMapCandidate>;
    /// <summary>Ancestors and units the last Related met that are not in this index (the RTL, a library).</summary>
    property Outside: TArray<string> read FOutside;
    /// <summary>A map as the index sees it now.</summary>
    /// <param name="pMap">The map.</param>
    /// <param name="pName">Its name.</param>
    /// <returns>Every node with its state, and every link between two nodes that were found.</returns>
    function Picture(const pMap: TCodeMap; const pName: string): TCodeMapPicture;
  end;

/// <summary>Whether `related` can answer a question about a symbol of a kind.</summary>
/// <param name="pKind">The kind, as the index calls it.</param>
/// <param name="pKin">What to look for.</param>
/// <returns>False for the ancestors of a routine, the callers of a field, and so on.</returns>
function KinFits(const pKind: string; pKin: TCodeMapKin): Boolean;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.Generics.Defaults,
  DRagLint.Charts.Overload,
  DRagLint.Charts.Question,
  DRagLint.Query.Flow.Types,
  DRagLint.Query.Fuzzy,
  DRagLint.Storage.SQLite;

const
  UNIT_KINDS: TArray<string> = ['unit', 'program', 'package', 'library'];
  TYPE_KINDS: TArray<string> = ['class', 'interface', 'record', 'object', 'enum', 'type', 'classref', 'set', 'alias'];
  ROUTINE_KINDS: TArray<string> = ['method', 'procedure', 'function', 'constructor', 'destructor'];
  DATA_KINDS: TArray<string> = ['field', 'property', 'var', 'const'];
  FIELD_KIND = 'field';
  MAX_NEAREST = 3;
  { one letter of the name counts more than any difference in the parameter types }
  NAME_WEIGHT = 1000;
  CERTAIN = 'certain';
  OWNED_CTE = 'WITH RECURSIVE d(id) AS (SELECT id FROM symbols WHERE id IN (%s) UNION SELECT s.id FROM symbols s JOIN d ON s.parent_id = d.id) ';
  { Where an indirect edge starts: its routine, else (an event set in a form) the class that has the handler, else the routine
    around the line that hands it over. }
  { what the source writes when a dataset or a timer runs its event handlers }
  STARTING_NAMES: TArray<string> = ['Post', 'Open', 'Close', 'Edit', 'Append', 'Insert', 'Cancel', 'Delete', 'Refresh', 'AppendRecord',
    'InsertRecord', 'First', 'Last', 'Next', 'Prior', 'MoveBy', 'GotoBookmark', 'Locate', 'FindKey', 'GotoKey', 'ExecSQL', 'ExecProc', 'Execute',
    'Active', 'Enabled', 'Interval', 'ApplyUpdates'];
  INDIRECT_FROM = 'COALESCE(i.caller_symbol_id, CASE WHEN i.kind = ''dfm-event'' THEN (SELECT h.parent_id FROM symbols h WHERE h.id = i.target_symbol_id) ' +
    'ELSE (SELECT b.enclosing_symbol_id FROM refs b WHERE b.file_id = i.bind_file_id AND b.start_line = i.bind_line AND b.enclosing_symbol_id IS NOT NULL ' +
    'ORDER BY b.start_col LIMIT 1) END)';

  { Not the class name in the heading of a method body, `function TItem.Copy: TItem`: the first one there says whose method it is, and
    is no use of the class. r = the row of refs. }
  NOT_IN_HEADING = ' AND NOT (EXISTS (SELECT 1 FROM symbols m JOIN symbols p ON p.id = m.parent_id LEFT JOIN symbols g ON g.id = p.parent_id ' +
    'WHERE m.id = r.enclosing_symbol_id AND m.impl_start_line = r.start_line AND (p.name = r.name_text COLLATE NOCASE OR g.name = r.name_text COLLATE NOCASE)) ' +
    'AND NOT EXISTS (SELECT 1 FROM refs q WHERE q.file_id = r.file_id AND q.start_line = r.start_line AND q.start_col < r.start_col ' +
    'AND q.name_text = r.name_text COLLATE NOCASE))';

type
  { A typed name in its parts. }
  TTypedName = record
    Base: string;       { without type parameters }
    Generic: string;    { 'T' of 'TList<T>'; '' = none }
    HasGeneric: Boolean;
    Selector: string;   { '(Integer)' or '@42' }
    constructor Create(const pTyped: string);
  end;

constructor TTypedName.Create(const pTyped: string);
begin
  var Name: string;
  SplitOverloadSelector(pTyped.Trim, Name, Selector);
  Base:= Name;
  Generic:= '';
  HasGeneric:= Name.EndsWith('>');
  var Open: Integer:= Base.IndexOf('<');
  while Open >= 0 do
  begin
    var Close: Integer:= Open;
    var Depth: Integer:= 0;
    repeat
      if Base.Chars[Close] = '<' then Inc(Depth);
      if Base.Chars[Close] = '>' then Dec(Depth);
      Inc(Close);
    until (Depth = 0) or (Close >= Base.Length);
    { type parameters inside the name, Unit.TList<T>.Add, are not those of the symbol }
    Generic:= if Close = Base.Length then Base.Substring(Open + 1).TrimRight(['>']) else '';
    Base:= Base.Remove(Open, Close - Open);
    Open:= Base.IndexOf('<');
  end;
end;

function Squeezed(const pText: string): string;
begin
  Result:= pText.Replace(' ', '').Replace(';', ',').ToLowerInvariant;
end;

function IdList(const pIds: TArray<Integer>): string;
begin
  var Parts: TArray<string>;
  SetLength(Parts, Length(pIds));
  for var I: Integer:= 0 to High(pIds) do Parts[I]:= IntToStr(pIds[I]);
  Result:= string.Join(',', Parts);
end;

function AllowedKinds: TArray<string>;
begin
  Result:= UNIT_KINDS + TYPE_KINDS + ROUTINE_KINDS + DATA_KINDS;
end;

function BareName(const pName: string): string;
begin
  Result:= pName.Substring(pName.LastIndexOf('.') + 1);
end;

function TCodeMapPicture.Broken: Integer;
begin
  Result:= 0;
  for var Spot: TCodeMapSpot in Spots do
    if Spot.State <> cmsOk then Inc(Result);
end;

constructor TCodeMapIndex.Create(const pDbPath: string);
begin
  inherited Create;
  FById:= TDictionary<Integer, TCodeMapTarget>.Create;
  FDecls:= TDictionary<Integer, TArray<TDecl>>.Create;
  FLinks:= TDictionary<TLinkKey, TCodeMapLink>.Create;
  FIndex:= TChartsIndex.Create(pDbPath);
  FDb:= pDbPath;
  { the project folder is the one that holds _D-RAG }
  FRoot:= ExtractFilePath(ExpandFileName(pDbPath));
  if SameText(ExtractFileName(ExcludeTrailingPathDelimiter(FRoot)), '_D-RAG') then FRoot:= ExtractFilePath(ExcludeTrailingPathDelimiter(FRoot));
end;

destructor TCodeMapIndex.Destroy;
begin
  FFlow.Free;
  FStore:= nil;
  FIndex.Free;
  FLinks.Free;
  FDecls.Free;
  FById.Free;
  inherited Destroy;
end;

{ A file in another top folder or on another drive, such as the RTL: its name alone. The way there would show folders of this machine. }
function TCodeMapIndex.ShortPath(const pPath: string): string;

  function TopFolder(const pFull: string): string;
  begin
    Result:= pFull.Substring(0, pFull.IndexOf('\', ExtractFileDrive(pFull).Length + 1) + 1);
  end;

begin
  Result:= if SameText(TopFolder(pPath), TopFolder(FRoot)) then ExtractRelativePath(FRoot, pPath).Replace('\', '/') else ExtractFileName(pPath);
end;

{ ---------- names ---------- }

function TCodeMapIndex.RowsOf(const pWhere: string): TObjectList<TIndexRow>;
begin
  Result:= FIndex.Query('SELECT s.id AS id, s.kind AS kind, s.qualified_name AS qname, s.start_line AS line, s.end_line AS last, ' +
    's.generic_params AS generic, f.path AS path FROM symbols s JOIN files f ON f.id = s.file_id WHERE s.kind IN (' +
    TChartsIndex.SqlInList(AllowedKinds) + ') AND ' + pWhere + ' ORDER BY s.qualified_name, f.path, s.start_line, s.start_col');
end;

{ The rows as symbols: rows with the same name, type parameters and parameter types are one. The names come out in full. }
function TCodeMapIndex.GroupsOf(const pRows: TObjectList<TIndexRow>): TArray<TCodeMapTarget>;
begin
  Result:= nil;
  var Params: TDictionary<Integer, string>:= TDictionary<Integer, string>.Create;
  var At: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  var Places: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  var Spans: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  try
    var Known: string:= '';
    for var Row: TIndexRow in pRows do
    begin
      var QName: string:= Row.S('qname');
      var IsRoutine: Boolean:= MatchStr(Row.S('kind'), ROUTINE_KINDS);
      if IsRoutine and (QName <> Known) then
        for var Pick: TOverloadPick in OverloadsOf(FIndex, QName) do Params.AddOrSetValue(Pick.Id, Pick.Params);
      Known:= QName;
      var Full: string:= QName;
      if IsRoutine then Full:= Format('%s(%s)', [QName, Params[Row.I('id')]])
      else if Row.S('generic') <> '' then Full:= Format('%s<%s>', [QName, Row.S('generic')]);
      var Key: string:= Squeezed(Full);
      var Pos: Integer;
      if not At.TryGetValue(Key, Pos) then
      begin
        Pos:= Length(Result);
        At.Add(Key, Pos);
        Spans.Add(Key, -1);
        var Fresh: TCodeMapTarget:= Default(TCodeMapTarget);
        Fresh.Name:= Full;
        Fresh.Kind:= Row.S('kind');
        Result:= Result + [Fresh];
      end;
      Result[Pos].Ids:= Result[Pos].Ids + [Row.I('id')];
      { a forward declaration is no place of its own; the widest row is the declaration }
      if Places.TryAdd(Key + '|' + Row.S('path') + (if IsRoutine then '|' + Row.S('line') else ''), True) then Inc(Result[Pos].Places);
      if Row.I('last') - Row.I('line') <= Spans[Key] then Continue;
      Spans[Key]:= Row.I('last') - Row.I('line');
      Result[Pos].FilePath:= ShortPath(Row.S('path'));
      Result[Pos].FullPath:= Row.S('path');
      Result[Pos].Line:= Row.I('line');
    end;
  finally
    Spans.Free;
    Places.Free;
    At.Free;
    Params.Free;
  end;
end;

{ The name without what it does not need: the only routine of its name goes without parameter types. }
function StoredName(const pGroup: TCodeMapTarget; const pAll: TArray<TCodeMapTarget>): string;
begin
  Result:= TTypedName.Create(pGroup.Name).Base;
  for var Other: TCodeMapTarget in pAll do
    if (Other.Name <> pGroup.Name) and SameText(TTypedName.Create(Other.Name).Base, Result) then Exit(pGroup.Name);
end;

{ Whether `@42` or `@Unit.pas:42` names one of pIds. The line of another symbol is no error here: a typed name can mean several. }
function IsAtLine(const pIndex: TChartsIndex; const pQName, pSelector: string; const pIds: TArray<Integer>): Boolean;
begin
  try
    Result:= TArray.Contains<Integer>(pIds, Integer(PickOverload(pIndex, pQName, pSelector).Id));
  except
    on E: EChartsQuestion do Result:= False;
  end;
end;

function TCodeMapIndex.Choose(const pTyped: string; const pRows: TObjectList<TIndexRow>; out pChosen: TCodeMapTarget; out pForms: TArray<string>): TCodeMapState;
begin
  pChosen:= Default(TCodeMapTarget);
  pForms:= nil;
  var Typed: TTypedName:= TTypedName.Create(pTyped);
  var All: TArray<TCodeMapTarget>:= GroupsOf(pRows);
  var Fits: TArray<TCodeMapTarget>:= nil;
  var Plain: TArray<TCodeMapTarget>:= nil;
  for var Group: TCodeMapTarget in All do
  begin
    var Name: TTypedName:= TTypedName.Create(Group.Name);
    if Typed.HasGeneric and (Squeezed(Name.Generic) <> Squeezed(Typed.Generic)) then Continue;
    if Typed.Selector.StartsWith('(') and (Squeezed(Name.Selector) <> Squeezed(Typed.Selector)) then Continue;
    if Typed.Selector.StartsWith('@') and ((Name.Selector = '') or not IsAtLine(FIndex, Name.Base, Typed.Selector, Group.Ids)) then Continue;
    Fits:= Fits + [Group];
    if (Name.Generic = '') and (Name.Selector = '') then Plain:= Plain + [Group];
  end;
  { `Unit.TList` beside `Unit.TList<T>`: the name as typed is the full name of the plain one }
  if (Length(Fits) > 1) and (Length(Plain) = 1) and not Typed.HasGeneric then
  begin
    var SameBase: Boolean:= True;
    for var Fit: TCodeMapTarget in Fits do SameBase:= SameBase and SameText(TTypedName.Create(Fit.Name).Base, Plain[0].Name);
    if SameBase then Fits:= Plain;
  end;
  if Fits = nil then
  begin
    for var Group: TCodeMapTarget in All do pForms:= pForms + [StoredName(Group, All)];
    Exit(cmsMissing);
  end;
  if Length(Fits) > 1 then
  begin
    for var Fit: TCodeMapTarget in Fits do pForms:= pForms + [StoredName(Fit, All)];
    Exit(cmsAmbiguous);
  end;
  pChosen:= Fits[0];
  pChosen.Name:= StoredName(Fits[0], All);
  Result:= cmsOk;
end;

{ pExact: the name must be the whole qualified name, as a map stores it. Else the bare name and the last parts do as well. }
function TCodeMapIndex.Find(const pTyped: string; pExact: Boolean; out pChosen: TCodeMapTarget; out pForms: TArray<string>): TCodeMapState;
begin
  var Base: string:= TTypedName.Create(pTyped).Base;
  var Quoted: string:= '''' + TChartsIndex.SqlText(Base) + ''' COLLATE NOCASE';
  var Rows: TObjectList<TIndexRow>:= RowsOf('s.qualified_name = ' + Quoted);
  try
    if (Rows.Count = 0) and not pExact then
    begin
      FreeAndNil(Rows);
      var Tail: string:= '';
      if Base.Contains('.') then
        Tail:= Format(' AND substr(s.qualified_name, -%d) = ''.%s'' COLLATE NOCASE', [Base.Length + 1, TChartsIndex.SqlText(Base)]);
      Rows:= RowsOf(Format('s.name = ''%s'' COLLATE NOCASE%s', [TChartsIndex.SqlText(BareName(Base)), Tail]));
    end;
    Result:= Choose(pTyped, Rows, pChosen, pForms);
  finally
    Rows.Free;
  end;
end;

function TCodeMapIndex.Nearest(const pName: string): TArray<string>;
begin
  var Base: string:= TTypedName.Create(pName).Base;
  var Where: string:= Format('(s.name = ''%s'' COLLATE NOCASE', [TChartsIndex.SqlText(BareName(Base))]);
  if Base.Contains('.') then
    Where:= Where + Format(' OR s.parent_id IN (SELECT p.id FROM symbols p WHERE p.qualified_name = ''%s'' COLLATE NOCASE)',
      [TChartsIndex.SqlText(Base.Substring(0, Base.LastIndexOf('.')))]);
  { a unit has no owner to look into, with or without a dot in its name }
  Where:= Where + ' OR s.kind IN (' + TChartsIndex.SqlInList(UNIT_KINDS) + '))';
  var Rows: TObjectList<TIndexRow>:= RowsOf(Where);
  try
    { more than half of the letters differ: no help }
    for var I: Integer:= Rows.Count - 1 downto 0 do
      if LevenshteinDistance(Rows[I].S('qname'), Base) * 2 > Base.Length then Rows.Delete(I);
    var All: TArray<TCodeMapTarget>:= GroupsOf(Rows);
    var Names: TArray<string>:= nil;
    var Far: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
    try
      for var Group: TCodeMapTarget in All do
      begin
        var Name: string:= StoredName(Group, All);
        var Distance: Integer:= LevenshteinDistance(TTypedName.Create(Name).Base, Base);
        { overloads of one name: the parameter types decide, after every other name }
        if Far.TryAdd(Name, Distance * NAME_WEIGHT + Min(LevenshteinDistance(Name, pName), NAME_WEIGHT - 1)) then Names:= Names + [Name];
      end;
      TArray.Sort<string>(Names, TComparer<string>.Construct(
        function(const pA, pB: string): Integer
        begin
          Result:= CompareValue(Far[pA], Far[pB]);
          if Result = 0 then Result:= CompareNames(pA, pB);
        end));
      Result:= Copy(Names, 0, MAX_NEAREST);
    finally
      Far.Free;
    end;
  finally
    Rows.Free;
  end;
end;

function TCodeMapIndex.Resolve(const pTyped: string): TCodeMapTarget;
begin
  var Forms: TArray<string>;
  case Find(pTyped, {pExact=}False, Result, Forms) of
    cmsAmbiguous:
      raise ECodeMapName.CreateFmt('%s means %d symbols; name one: %s', [pTyped, Length(Forms), string.Join('; ', Forms)]);
    cmsMissing:
      begin
        if Forms = nil then Forms:= Nearest(pTyped);
        raise ECodeMapName.Create('not in the index: ' + pTyped + (if Forms = nil then '' else '. Nearest: ' + string.Join('; ', Forms)));
      end;
  end;
end;

{ The symbol of a row that has one of pKinds, or of its nearest owner that has; Name = '' when there is none. }
function TCodeMapIndex.TargetOf(pId: Integer; const pKinds: TArray<string>): TCodeMapTarget;
begin
  Result:= Default(TCodeMapTarget);
  var Id: Integer:= pId;
  while Id <> 0 do
  begin
    var Name, Kind: string;
    var Rows: TObjectList<TIndexRow>:= FIndex.Query('SELECT kind, qualified_name AS qname, parent_id AS parent FROM symbols WHERE id = ' + IntToStr(Id));
    try
      if Rows.Count = 0 then Exit;
      Kind:= Rows[0].S('kind');
      Name:= Rows[0].S('qname');
      if not MatchStr(Kind, pKinds) then
      begin
        Id:= Rows[0].I('parent');
        Continue;
      end;
    finally
      Rows.Free;
    end;
    if FById.TryGetValue(Id, Result) then Exit;
    var Same: TObjectList<TIndexRow>:= RowsOf('s.qualified_name = ''' + TChartsIndex.SqlText(Name) + '''');
    try
      var All: TArray<TCodeMapTarget>:= GroupsOf(Same);
      for var Group: TCodeMapTarget in All do
      begin
        var Known: TCodeMapTarget:= Group;
        Known.Name:= StoredName(Group, All);
        for var Each: Integer in Group.Ids do FById.AddOrSetValue(Each, Known);
      end;
    finally
      Same.Free;
    end;
    FById.TryGetValue(Id, Result);
    Exit;
  end;
end;

{ ---------- where a place belongs ---------- }

{ The innermost type or routine declared around a line, else the unit. The index gives a place inside a declaration (the type
  of a field) no owner. }
function TCodeMapIndex.DeclAt(pFile, pLine: Integer): Integer;
begin
  var Decls: TArray<TDecl>;
  if not FDecls.TryGetValue(pFile, Decls) then
  begin
    var Rows: TObjectList<TIndexRow>:= FIndex.Query(Format('SELECT id, start_line AS line, end_line AS last, kind FROM symbols WHERE file_id = %d ' +
      'AND kind IN (%s) ORDER BY id', [pFile, TChartsIndex.SqlInList(UNIT_KINDS + TYPE_KINDS + ROUTINE_KINDS)]));
    try
      for var Row: TIndexRow in Rows do
      begin
        var Decl: TDecl;
        Decl.Id:= Row.I('id');
        Decl.First:= Row.I('line');
        Decl.Last:= if MatchStr(Row.S('kind'), UNIT_KINDS) then MaxInt else Row.I('last');
        Decls:= Decls + [Decl];
      end;
    finally
      Rows.Free;
    end;
    FDecls.Add(pFile, Decls);
  end;
  Result:= 0;
  var Best: Integer:= MaxInt;
  for var Decl: TDecl in Decls do
    if InRange(pLine, Decl.First, Decl.Last) and ((Result = 0) or (Decl.Last - Decl.First < Best)) then
    begin
      Result:= Decl.Id;
      Best:= Decl.Last - Decl.First;
    end;
end;

{ The symbol a row with the columns enc, file and line starts from. }
function TCodeMapIndex.SourceOf(const pRow: TIndexRow): Integer;
begin
  Result:= pRow.I('enc');
  if Result = 0 then Result:= DeclAt(pRow.I('file'), pRow.I('line'));
end;

function TCodeMapIndex.OwnedIds(const pIds: TArray<Integer>): TArray<Integer>;
begin
  var Rows: TObjectList<TIndexRow>:= FIndex.Query(Format(OWNED_CTE, [IdList(pIds)]) + 'SELECT id FROM d ORDER BY id');
  try
    SetLength(Result, Rows.Count);
    for var I: Integer:= 0 to Rows.Count - 1 do Result[I]:= Rows[I].I('id');
  finally
    Rows.Free;
  end;
end;

{ ---------- the links of a map ---------- }

procedure TCodeMapIndex.Tie(const pOwner: TDictionary<Integer, Integer>; pFrom, pTo: Integer; pRelation: TCodeMapRelation; pCertain: Boolean);
begin
  var Key: TLinkKey;
  if not pOwner.TryGetValue(pFrom, Key.FromSpot) or not pOwner.TryGetValue(pTo, Key.ToSpot) or (Key.FromSpot = Key.ToSpot) then Exit;
  Key.Relation:= pRelation;
  var Link: TCodeMapLink;
  if not FLinks.TryGetValue(Key, Link) then
  begin
    Link:= Default(TCodeMapLink);
    Link.FromSpot:= Key.FromSpot;
    Link.ToSpot:= Key.ToSpot;
    Link.Relation:= pRelation;
  end;
  Inc(Link.Count);
  Link.Certain:= Link.Certain or pCertain;
  FLinks.AddOrSetValue(Key, Link);
end;

{ Calls, and the places that name a type or touch a field. pRoots = the symbols of all nodes, pExact = the same without what they own. }
procedure TCodeMapIndex.TieRefs(const pOwner: TDictionary<Integer, Integer>; const pExact, pRoots: TArray<Integer>);
const
  PLACE = 'r.enclosing_symbol_id AS enc, r.file_id AS file, r.start_line AS line';
begin
  var Rows: TObjectList<TIndexRow>:= FIndex.Query(Format(OWNED_CTE, [IdList(pRoots)]) + 'SELECT ' + PLACE +
    ', e.target_symbol_id AS target, e.confidence AS confidence, e.edge_kind AS edge FROM call_edges e JOIN refs r ON r.id = e.ref_id ' +
    'WHERE e.target_symbol_id IN (SELECT id FROM d)');
  try
    for var Row: TIndexRow in Rows do
      Tie(pOwner, SourceOf(Row), Row.I('target'), (if Row.S('edge') = '' then cmrCalls else cmrHands), Row.S('confidence') = CERTAIN);
  finally
    Rows.Free;
  end;
  Rows:= FIndex.Query('SELECT ' + PLACE + ', r.symbol_id AS target, r.kind AS kind, r.access_mode AS mode, t.kind AS tkind FROM refs r ' +
    'JOIN symbols t ON t.id = r.symbol_id WHERE r.symbol_id IN (' + IdList(pExact) + ')' + NOT_IN_HEADING);
  try
    for var Row: TIndexRow in Rows do
    begin
      if MatchStr(Row.S('tkind'), TYPE_KINDS) then Tie(pOwner, SourceOf(Row), Row.I('target'), cmrUses, True);
      if not MatchStr(Row.S('tkind'), DATA_KINDS) then Continue;
      var Mode: string:= Row.S('mode');
      var Writes: Boolean:= MatchStr(Mode, ['write', 'readwrite']) or ((Mode = '') and (Row.S('kind') = 'write'));
      { handed to a var parameter: the routine may write it }
      if Writes or (Mode = 'var') then Tie(pOwner, SourceOf(Row), Row.I('target'), cmrWrites, Writes);
      if not Writes or (Mode = 'readwrite') then Tie(pOwner, SourceOf(Row), Row.I('target'), cmrReads, True);
    end;
  finally
    Rows.Free;
  end;
end;

procedure TCodeMapIndex.TieIndirect(const pOwner: TDictionary<Integer, Integer>; const pRoots: TArray<Integer>);
begin
  var Rows: TObjectList<TIndexRow>:= FIndex.Query(Format(OWNED_CTE, [IdList(pRoots)]) + 'SELECT ' + INDIRECT_FROM +
    ' AS enc, i.bind_file_id AS file, i.bind_line AS line, i.target_symbol_id AS target FROM indirect_edges i WHERE i.target_symbol_id IN (SELECT id FROM d)');
  try
    for var Row: TIndexRow in Rows do Tie(pOwner, SourceOf(Row), Row.I('target'), cmrHands, True);
  finally
    Rows.Free;
  end;
end;

procedure TCodeMapIndex.TieTypes(const pOwner: TDictionary<Integer, Integer>; const pExact: TArray<Integer>);
begin
  var Rows: TObjectList<TIndexRow>:= FIndex.Query(Format('SELECT symbol_id AS heir, ancestor_symbol_id AS ancestor FROM type_ancestors ' +
    'WHERE symbol_id IN (%0:s) AND ancestor_symbol_id IN (%0:s)', [IdList(pExact)]));
  try
    for var Row: TIndexRow in Rows do
    begin
      Tie(pOwner, Row.I('heir'), Row.I('ancestor'), cmrInherits, True);
      { the name in `class(TBase)` is that same fact, not a use of its own }
      var Key: TLinkKey;
      if not pOwner.TryGetValue(Row.I('heir'), Key.FromSpot) or not pOwner.TryGetValue(Row.I('ancestor'), Key.ToSpot) then Continue;
      Key.Relation:= cmrUses;
      var Link: TCodeMapLink;
      if not FLinks.TryGetValue(Key, Link) then Continue;
      Dec(Link.Count);
      if Link.Count > 0 then FLinks[Key]:= Link else FLinks.Remove(Key);
    end;
  finally
    Rows.Free;
  end;
end;

procedure TCodeMapIndex.TieUnits(const pOwner: TDictionary<Integer, Integer>; const pExact: TArray<Integer>);
begin
  var Rows: TObjectList<TIndexRow>:= FIndex.Query(Format('SELECT a.id AS heir, b.id AS target FROM unit_uses u ' +
    'JOIN symbols a ON a.file_id = u.file_id AND a.id IN (%0:s) AND a.kind IN (%1:s) ' +
    'JOIN symbols b ON b.file_id = u.target_file_id AND b.id IN (%0:s) AND b.kind IN (%1:s)', [IdList(pExact), TChartsIndex.SqlInList(UNIT_KINDS)]));
  try
    for var Row: TIndexRow in Rows do Tie(pOwner, Row.I('heir'), Row.I('target'), cmrUses, True);
  finally
    Rows.Free;
  end;
end;

{ What the routines among some symbols start at run time (DRagLint.Query.Flow reads their bodies). The caller frees the list,
  not the rows. }
function TCodeMapIndex.StartedBy(const pIds: TArray<Integer>): TObjectList<TFlowRoutine>;
begin
  Result:= TObjectList<TFlowRoutine>.Create({AOwnsObjects=}False);
  var Rows: TObjectList<TIndexRow>:= nil;
  try
    Rows:= FIndex.Query(Format('SELECT id FROM symbols WHERE id IN (%s) AND kind IN (%s) ORDER BY id', [IdList(pIds), TChartsIndex.SqlInList(ROUTINE_KINDS)]));
    for var Row: TIndexRow in Rows do
    begin
      if FFlow = nil then
      begin
        FStore:= TSQLiteSymbolStore.CreateReadable(FDb, {AReadOnly=}True);
        FFlow:= TFlowGraph.Create(FStore);
      end;
      Result.Add(FFlow.Routine(Row.I('id')));
    end;
  except
    Result.Free;
    Rows.Free;
    raise;
  end;
  Rows.Free;
end;

{ A link that `flow` names one target for, and that is no call: `Post` runs the AfterPost handler, a message its handler. }
function IsStart(const pLink: TFlowLink): Boolean;
begin
  Result:= (pLink.Kind <> fkCall) and (pLink.TargetId > 0) and not pLink.IsCandidate;
end;

procedure TCodeMapIndex.TieStarts(const pOwner: TDictionary<Integer, Integer>);
begin
  var Routines: TObjectList<TFlowRoutine>:= StartedBy(pOwner.Keys.ToArray);
  try
    for var Routine: TFlowRoutine in Routines do
      for var Link: TFlowLink in Routine.Links do
        if IsStart(Link) then Tie(pOwner, Integer(Routine.Id), Integer(Link.TargetId), cmrStarts, Link.Confidence = fcHigh); // a symbol id, far below 2^31
  finally
    Routines.Free;
  end;
end;

procedure TCodeMapIndex.AddStarted(var pFound: TArray<TCodeMapCandidate>; const pSubject: TCodeMapTarget; const pOwned: TArray<Integer>);
begin
  var Routines: TObjectList<TFlowRoutine>:= StartedBy(pOwned);
  try
    for var Routine: TFlowRoutine in Routines do
      for var Link: TFlowLink in Routine.Links do
        if IsStart(Link) and not TArray.Contains<Integer>(pOwned, Integer(Link.TargetId)) then // a symbol id, far below 2^31
          AddCandidate(pFound, pSubject, Integer(Link.TargetId), ROUTINE_KINDS, cmrStarts, Link.Confidence = fcHigh);
  finally
    Routines.Free;
  end;
end;

{ The components that have an event handler among some symbols: from the form files and from `X.AfterPost:= Handler`. }
function TCodeMapIndex.HandledComponents(const pIds: TArray<Integer>): TArray<string>;
begin
  Result:= nil;
  var Rows: TObjectList<TIndexRow>:= FIndex.Query(Format('SELECT c.name AS name FROM symbols h JOIN string_literals l ON l.text = h.name AND l.kind = ''dfm-prop'' ' +
    'JOIN symbols c ON c.id = l.symbol_id WHERE h.id IN (%0:s) AND h.kind IN (%1:s) ' +
    'UNION SELECT w.receiver_text FROM refs r JOIN symbols h ON h.id = r.symbol_id JOIN refs w ON w.file_id = r.file_id AND w.start_line = r.start_line ' +
    'WHERE r.symbol_id IN (%0:s) AND h.kind IN (%1:s) AND w.receiver_text IS NOT NULL AND (w.name_text LIKE ''On%%'' OR w.name_text LIKE ''After%%'' ' +
    'OR w.name_text LIKE ''Before%%'')',
    [IdList(pIds), TChartsIndex.SqlInList(ROUTINE_KINDS)]));
  try
    for var Row: TIndexRow in Rows do
    begin
      var Name: string:= Row.S('name');
      Name:= UpperCase(Name.Substring(Name.LastIndexOf('.') + 1));
      if (Name <> '') and not TArray.Contains<string>(Result, Name) then Result:= Result + [Name];
    end;
  finally
    Rows.Free;
  end;
end;

{ The routines whose Post, Open, Enabled:= True and so on run an event handler: those that name its component there, when `flow` agrees. }
procedure TCodeMapIndex.AddStarters(var pFound: TArray<TCodeMapCandidate>; const pSubject: TCodeMapTarget; const pOwned: TDictionary<Integer, Boolean>);
begin
  var Names: TArray<string>:= HandledComponents(pOwned.Keys.ToArray);
  if Names = nil then Exit;
  var Sources: TArray<Integer>:= nil;
  var Rows: TObjectList<TIndexRow>:= FIndex.Query('SELECT DISTINCT enclosing_symbol_id AS enc, receiver_text AS recv FROM refs WHERE name_text IN (' +
    TChartsIndex.SqlInList(STARTING_NAMES) + ') AND receiver_text IS NOT NULL AND enclosing_symbol_id IS NOT NULL ORDER BY enclosing_symbol_id');
  try
    for var Row: TIndexRow in Rows do
    begin
      var Receiver: string:= Row.S('recv');
      Receiver:= UpperCase(Receiver.Substring(Receiver.LastIndexOf('.') + 1));
      if TArray.Contains<string>(Names, Receiver) and not pOwned.ContainsKey(Row.I('enc')) and not TArray.Contains<Integer>(Sources, Row.I('enc')) then
        Sources:= Sources + [Row.I('enc')];
    end;
  finally
    Rows.Free;
  end;
  if Sources = nil then Exit;
  var Routines: TObjectList<TFlowRoutine>:= StartedBy(Sources);
  try
    for var Routine: TFlowRoutine in Routines do
      for var Link: TFlowLink in Routine.Links do
        if IsStart(Link) and pOwned.ContainsKey(Integer(Link.TargetId)) then // a symbol id, far below 2^31
          AddCandidate(pFound, pSubject, Integer(Routine.Id), ROUTINE_KINDS, cmrStarts, Link.Confidence = fcHigh);
  finally
    Routines.Free;
  end;
end;

{ A node inside another one: only its nearest owner on the map is linked to it. }

procedure TCodeMapIndex.TieOwners(const pSpots: TArray<TCodeMapSpot>; const pOwned: TArray<TArray<Integer>>; const pOwner: TDictionary<Integer, Integer>);
begin
  for var I: Integer:= 0 to High(pSpots) do
  begin
    if pSpots[I].State <> cmsOk then Continue;
    var Nearest: Integer:= -1;
    for var J: Integer:= 0 to High(pSpots) do
    begin
      if (J = I) or not TArray.Contains<Integer>(pOwned[J], pSpots[I].Target.Ids[0]) then Continue;
      if (Nearest < 0) or (Length(pOwned[J]) < Length(pOwned[Nearest])) then Nearest:= J;
    end;
    if Nearest >= 0 then Tie(pOwner, pSpots[Nearest].Target.Ids[0], pSpots[I].Target.Ids[0], cmrContains, True);
  end;
end;

function TCodeMapIndex.SortedLinks: TArray<TCodeMapLink>;
begin
  Result:= FLinks.Values.ToArray;
  TArray.Sort<TCodeMapLink>(Result, TComparer<TCodeMapLink>.Construct(
    function(const pA, pB: TCodeMapLink): Integer
    begin
      Result:= CompareValue(pA.FromSpot, pB.FromSpot);
      if Result = 0 then Result:= CompareValue(pA.ToSpot, pB.ToSpot);
      if Result = 0 then Result:= CompareValue(Ord(pA.Relation), Ord(pB.Relation));
    end));
end;

function TCodeMapIndex.Picture(const pMap: TCodeMap; const pName: string): TCodeMapPicture;
begin
  Result.Name:= pName;
  Result.Note:= pMap.Note;
  Result.Links:= nil;
  SetLength(Result.Spots, Length(pMap.Nodes));
  FLinks.Clear;
  var Exact: TArray<Integer>:= nil;
  var Owned: TArray<TArray<Integer>>;
  SetLength(Owned, Length(Result.Spots));
  var Order: TArray<Integer>:= nil;
  for var I: Integer:= 0 to High(Result.Spots) do
  begin
    var Spot: TCodeMapSpot:= Default(TCodeMapSpot);
    Spot.Node:= pMap.Nodes[I];
    Spot.State:= Find(Spot.Node.Name, {pExact=}True, Spot.Target, Spot.Instead);
    if (Spot.State = cmsMissing) and (Spot.Instead = nil) then Spot.Instead:= Nearest(Spot.Node.Name);
    if Spot.State = cmsOk then
    begin
      Exact:= Exact + Spot.Target.Ids;
      Owned[I]:= OwnedIds(Spot.Target.Ids);
      Order:= Order + [I];
    end;
    Result.Spots[I]:= Spot;
  end;
  if Exact = nil then Exit;
  { an owner has more symbols than what is inside it: the inner node takes its own back }
  var Sizes: TArray<TArray<Integer>>:= Owned;
  TArray.Sort<Integer>(Order, TComparer<Integer>.Construct(
    function(const pA, pB: Integer): Integer
    begin
      Result:= CompareValue(Length(Sizes[pB]), Length(Sizes[pA]));
      if Result = 0 then Result:= CompareValue(pA, pB);
    end));
  var Owner: TDictionary<Integer, Integer>:= TDictionary<Integer, Integer>.Create;
  try
    for var I: Integer in Order do
      for var Id: Integer in Owned[I] do Owner.AddOrSetValue(Id, I);
    TieRefs(Owner, Exact, Exact);
    TieIndirect(Owner, Exact);
    TieTypes(Owner, Exact);
    TieUnits(Owner, Exact);
    if Length(Order) > 1 then TieStarts(Owner);
    TieOwners(Result.Spots, Owned, Owner);
  finally
    Owner.Free;
  end;
  Result.Links:= SortedLinks;
end;

{ ---------- the neighbours of a symbol ---------- }

procedure TCodeMapIndex.AddCandidate(var pFound: TArray<TCodeMapCandidate>; const pSubject: TCodeMapTarget; pId: Integer; const pKinds: TArray<string>;
  pRelation: TCodeMapRelation; pCertain: Boolean);
begin
  var Target: TCodeMapTarget:= TargetOf(pId, pKinds);
  if (Target.Name = '') or SameText(Target.Name, pSubject.Name) then Exit;
  for var I: Integer:= 0 to High(pFound) do
    if (pFound[I].Target.Name = Target.Name) and (pFound[I].Relation = pRelation) then
    begin
      Inc(pFound[I].Count);
      pFound[I].Certain:= pFound[I].Certain or pCertain;
      Exit;
    end;
  var Fresh: TCodeMapCandidate;
  Fresh.Target:= Target;
  Fresh.Relation:= pRelation;
  Fresh.Count:= 1;
  Fresh.Certain:= pCertain;
  pFound:= pFound + [Fresh];
end;

function TCodeMapIndex.Calls(const pSubject: TCodeMapTarget; pOutgoing: Boolean): TArray<TCodeMapCandidate>;
begin
  Result:= nil;
  var Owned: TDictionary<Integer, Boolean>:= TDictionary<Integer, Boolean>.Create;
  var Rows: TObjectList<TIndexRow>:= nil;
  try
    for var Id: Integer in OwnedIds(pSubject.Ids) do Owned.Add(Id, True);
    var Cte: string:= Format(OWNED_CTE, [IdList(pSubject.Ids)]);
    var Inside: string:= ' IN (SELECT id FROM d)';
    Rows:= FIndex.Query(Cte +
      'SELECT r.enclosing_symbol_id AS enc, r.file_id AS file, r.start_line AS line, e.target_symbol_id AS target, e.confidence AS confidence, ' +
      'e.edge_kind AS edge FROM call_edges e JOIN refs r ON r.id = e.ref_id WHERE ' +
      (if pOutgoing then 'r.enclosing_symbol_id' else 'e.target_symbol_id') + Inside +
      ' UNION ALL SELECT ' + INDIRECT_FROM + ', i.bind_file_id, i.bind_line, i.target_symbol_id, ''certain'', i.kind FROM indirect_edges i WHERE ' +
      (if pOutgoing then INDIRECT_FROM else 'i.target_symbol_id') + Inside);
    for var Row: TIndexRow in Rows do
    begin
      var Source: Integer:= SourceOf(Row);
      var Other: Integer:= if pOutgoing then Row.I('target') else Source;
      if Owned.ContainsKey(Other) then Continue;
      AddCandidate(Result, pSubject, Other, ROUTINE_KINDS + TYPE_KINDS + UNIT_KINDS, (if Row.S('edge') = '' then cmrCalls else cmrHands),
        Row.S('confidence') = CERTAIN);
    end;
    if pOutgoing then AddStarted(Result, pSubject, Owned.Keys.ToArray) else AddStarters(Result, pSubject, Owned);
  finally
    Rows.Free;
    Owned.Free;
  end;
end;

{ The routines and types that name a type or touch a field. }
function TCodeMapIndex.Users(const pSubject: TCodeMapTarget): TArray<TCodeMapCandidate>;
begin
  Result:= nil;
  var Owned: TArray<Integer>:= OwnedIds(pSubject.Ids);
  var Rows: TObjectList<TIndexRow>:= FIndex.Query('SELECT r.enclosing_symbol_id AS enc, r.file_id AS file, r.start_line AS line FROM refs r ' +
    'WHERE r.symbol_id IN (' + IdList(pSubject.Ids) + ')' + NOT_IN_HEADING);
  try
    for var Row: TIndexRow in Rows do
    begin
      var Source: Integer:= SourceOf(Row);
      if not TArray.Contains<Integer>(Owned, Source) then
        AddCandidate(Result, pSubject, Source, ROUTINE_KINDS + TYPE_KINDS + UNIT_KINDS, cmrUses, True);
    end;
  finally
    Rows.Free;
  end;
end;

{ The types a type or routine names. A place inside a declaration has no owner in the index, so the lines of the
  declaration are read too. }
function TCodeMapIndex.Used(const pSubject: TCodeMapTarget): TArray<TCodeMapCandidate>;
begin
  Result:= nil;
  var Owned: TArray<Integer>:= OwnedIds(pSubject.Ids);
  var Rows: TObjectList<TIndexRow>:= FIndex.Query(Format(OWNED_CTE, [IdList(pSubject.Ids)]) +
    'SELECT r.symbol_id AS target, r.enclosing_symbol_id AS enc, r.file_id AS file, r.start_line AS line FROM d ' +
    'JOIN refs r ON r.enclosing_symbol_id = d.id JOIN symbols t ON t.id = r.symbol_id WHERE t.kind IN (' + TChartsIndex.SqlInList(TYPE_KINDS) + ')' + NOT_IN_HEADING +
    ' UNION ALL SELECT r.symbol_id, r.enclosing_symbol_id, r.file_id, r.start_line FROM symbols s JOIN refs r ON r.file_id = s.file_id ' +
    'AND r.start_line BETWEEN s.start_line AND s.end_line AND r.enclosing_symbol_id IS NULL JOIN symbols t ON t.id = r.symbol_id ' +
    'WHERE s.id IN (' + IdList(pSubject.Ids) + ') AND t.kind IN (' + TChartsIndex.SqlInList(TYPE_KINDS) + ')');
  try
    for var Row: TIndexRow in Rows do
      if TArray.Contains<Integer>(Owned, SourceOf(Row)) and not TArray.Contains<Integer>(Owned, Row.I('target')) then
        AddCandidate(Result, pSubject, Row.I('target'), TYPE_KINDS, cmrUses, True);
  finally
    Rows.Free;
  end;
end;

function TCodeMapIndex.UnitUses(const pSubject: TCodeMapTarget; pOutgoing: Boolean): TArray<TCodeMapCandidate>;
begin
  Result:= nil;
  var Mine: string:= '(SELECT file_id FROM symbols WHERE id IN (' + IdList(pSubject.Ids) + '))';
  var Sql: string:= if pOutgoing then 'SELECT u.unit_name AS name, t.id AS other FROM unit_uses u LEFT JOIN symbols t ON t.file_id = u.target_file_id AND t.kind IN (%s) WHERE u.file_id IN %s'
    else 'SELECT u.unit_name AS name, t.id AS other FROM unit_uses u JOIN symbols t ON t.file_id = u.file_id AND t.kind IN (%s) WHERE u.target_file_id IN %s';
  var Rows: TObjectList<TIndexRow>:= FIndex.Query(Format(Sql, [TChartsIndex.SqlInList(UNIT_KINDS), Mine]));
  try
    for var Row: TIndexRow in Rows do
      if Row.I('other') <> 0 then AddCandidate(Result, pSubject, Row.I('other'), UNIT_KINDS, cmrUses, True)
      else if not TArray.Contains<string>(FOutside, Row.S('name')) then FOutside:= FOutside + [Row.S('name')];
  finally
    Rows.Free;
  end;
end;

{ All ancestors or all descendants, step by step. }
function TCodeMapIndex.Family(const pSubject: TCodeMapTarget; pUp: Boolean): TArray<TCodeMapCandidate>;
begin
  Result:= nil;
  var Seen: TDictionary<Integer, Boolean>:= TDictionary<Integer, Boolean>.Create;
  try
    for var Id: Integer in pSubject.Ids do Seen.AddOrSetValue(Id, True);
    var Level: TArray<Integer>:= pSubject.Ids;
    var Steps: Integer:= 0;
    while Level <> nil do
    begin
      Inc(Steps);
      var Sql: string:= if pUp then 'SELECT ancestor_symbol_id AS other, ancestor_name AS name FROM type_ancestors WHERE symbol_id IN (%s)'
        else 'SELECT symbol_id AS other, '''' AS name FROM type_ancestors WHERE ancestor_symbol_id IN (%s)';
      var Rows: TObjectList<TIndexRow>:= FIndex.Query(Format(Sql, [IdList(Level)]));
      Level:= nil;
      try
        for var Row: TIndexRow in Rows do
        begin
          var Other: Integer:= Row.I('other');
          if Other = 0 then
          begin
            if not TArray.Contains<string>(FOutside, Row.S('name')) then FOutside:= FOutside + [Row.S('name')];
            Continue;
          end;
          if Seen.ContainsKey(Other) then Continue;
          var Next: TCodeMapCandidate;
          Next.Target:= TargetOf(Other, TYPE_KINDS);
          Next.Relation:= cmrInherits;
          Next.Count:= Steps;
          Next.Certain:= True;
          Seen.AddOrSetValue(Other, True);
          if Next.Target.Name = '' then Continue;
          for var Id: Integer in Next.Target.Ids do Seen.AddOrSetValue(Id, True);
          Level:= Level + Next.Target.Ids;
          Result:= Result + [Next];
        end;
      finally
        Rows.Free;
      end;
    end;
  finally
    Seen.Free;
  end;
end;

{ A type: the fields it declares. A routine: the fields it reads or writes. }
function TCodeMapIndex.Fields(const pSubject: TCodeMapTarget): TArray<TCodeMapCandidate>;
begin
  Result:= nil;
  var IsType: Boolean:= MatchStr(pSubject.Kind, TYPE_KINDS);
  var Sql: string:= if IsType then Format('SELECT id AS other FROM symbols WHERE kind = ''%s'' AND parent_id IN (%s)', [FIELD_KIND, IdList(pSubject.Ids)])
    else Format(OWNED_CTE, [IdList(pSubject.Ids)]) + 'SELECT t.id AS other FROM d JOIN refs r ON r.enclosing_symbol_id = d.id ' +
      'JOIN symbols t ON t.id = r.symbol_id WHERE t.kind = ''' + FIELD_KIND + '''';
  var Rows: TObjectList<TIndexRow>:= FIndex.Query(Sql);
  try
    for var Row: TIndexRow in Rows do AddCandidate(Result, pSubject, Row.I('other'), [FIELD_KIND], (if IsType then cmrContains else cmrUses), True);
  finally
    Rows.Free;
  end;
end;

function KinFits(const pKind: string; pKin: TCodeMapKin): Boolean;
begin
  case pKin of
    cmkCallers, cmkCallees, cmkUses: Result:= not MatchStr(pKind, DATA_KINDS);
    cmkAncestors, cmkDescendants: Result:= MatchStr(pKind, TYPE_KINDS);
    cmkFields: Result:= MatchStr(pKind, TYPE_KINDS + ROUTINE_KINDS);
  else
    Result:= True;
  end;
end;

function TCodeMapIndex.Related(const pSubject: TCodeMapTarget; pKin: TCodeMapKin): TArray<TCodeMapCandidate>;
begin
  Result:= nil;
  FOutside:= nil;
  var IsUnit: Boolean:= MatchStr(pSubject.Kind, UNIT_KINDS);
  if not KinFits(pSubject.Kind, pKin) then raise ECodeMap.CreateFmt('%s is a %s: --kind %s does not fit it', [pSubject.Name, pSubject.Kind, CODE_MAP_KINS[pKin]]);
  case pKin of
    cmkCallers, cmkCallees: Result:= Calls(pSubject, pKin = cmkCallees);
    cmkUses: Result:= if IsUnit then UnitUses(pSubject, True) else Used(pSubject);
    cmkUsedBy: Result:= if IsUnit then UnitUses(pSubject, False) else Users(pSubject);
    cmkAncestors, cmkDescendants: Result:= Family(pSubject, pKin = cmkAncestors);
    cmkFields: Result:= Fields(pSubject);
  end;
  var BySteps: Boolean:= pKin in [cmkAncestors, cmkDescendants];
  TArray.Sort<TCodeMapCandidate>(Result, TComparer<TCodeMapCandidate>.Construct(
    function(const pA, pB: TCodeMapCandidate): Integer
    begin
      Result:= if BySteps then CompareValue(pA.Count, pB.Count) else 0;
      if Result = 0 then Result:= CompareNames(pA.Target.Name, pB.Target.Name);
      if Result = 0 then Result:= CompareValue(Ord(pA.Relation), Ord(pB.Relation));
    end));
  TArray.Sort<string>(FOutside, TComparer<string>.Construct(CompareNames));
end;

end.