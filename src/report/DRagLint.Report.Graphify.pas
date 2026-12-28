unit DRagLint.Report.Graphify;

{ drag-lint 2.1 -- `graph --format graphify`: the index as one graph.json in the NetworkX node-link form graphify reads
  (schema version 1).

  Only RESOLVED facts make a link: unit_uses rows with a target file, type_ancestors rows with a target type, call_edges
  and indirect_edges. The other graph formats match names; on drag-lint's own index 98 of 100 of those unit pairs have
  no `uses` behind them, so no code link here reads refs.name_text. What has no resolved target is counted, never drawn.

  Same index content, same bytes: ids and order come from paths, names and positions, never from row ids, and no clock
  value is written. Reads the index only. }

interface

uses
  System.Generics.Collections,
  FireDAC.Comp.Client,
  DRagLint.Core.OutputEncoding,
  DRagLint.Graph.DocLinks;

type
  /// <summary>What a graphify export holds.</summary>
  TGraphifyLevel = (glUnit, glSymbol);

  /// <summary>The caller's choices for one export.</summary>
  TGraphifyOptions = record
    /// <summary>glUnit = files only; glSymbol = files, types, routines and enum values.</summary>
    Level: TGraphifyLevel;
    /// <summary>Folder the node paths are relative to; '' = the version-control root above the project file, else the
    /// project folder.</summary>
    Root: string;
    /// <summary>Keep only the links that touch a node whose path or qualified name contains this; '' = all.</summary>
    NameFilter: string;
    /// <summary>True adds the fields and properties (symbol level only).</summary>
    WithMembers: Boolean;
    /// <summary>graph --with-docs: documents outside the index, already resolved against the same index; nil = none.
    /// The caller owns it; it is read during Create only.</summary>
    Docs: TDocLinks;
    /// <summary>graph --communities: lower-case unit name -> community id; nil = no community field. A node whose unit is not in it
    /// (an external or a document node, an unlinked unit) gets -1. The caller owns it; it is read while rendering.</summary>
    Communities: TDictionary<string, Integer>;
    /// <summary>2.2 (G15): True adds the rationale notes (NOTE / WHY / HACK / TODO comments) as nodes linked to the code they explain.</summary>
    Rationale: Boolean;
    /// <summary>True masks secret-looking tokens in the note text; a comment holding DL:UNMASK is kept as written.</summary>
    RationaleMask: Boolean;
    /// <summary>The most notes to draw (rationale class first); 0 = all. A cap that drops notes is said on the error output.</summary>
    RationaleMax: Integer;
  end;

  /// <summary>One loaded graphify export: read the index once, then write the document as often as needed.</summary>
  /// <remarks>
  /// Not thread-safe. Holds nodes and links in memory, no connection after Create returns.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.Graph.RenderedDocument (DRagLint.CLI.Graph.pas) ?, DRagLint.CLI.Graph.WriteGraphify (DRagLint.CLI.Graph.pas)</para>
  /// <para>Used in units: DRagLint.CLI.Graph</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TGraphifyExport = class  // dl:ok high-response@7d00 -- one job, one document: each loader reads one table into the node and link lists that only this class sees
  strict private
    type
      TRelation = (grImports, grInherits, grContains, grMethod, grCaseOf, grCalls, grReferences, grRationaleFor);
      { Weakest first: the strongest site decides what a link says. }
      TConfidence = (gcAmbiguous, gcInferred, gcExtracted);
      TNode = record
        Id: string;
        Caption: string;
        QName: string;
        Path: string;      { relative to the root, with '/' }
        Kind: string;
        Line: Integer;
        IsDocument: Boolean;
        IsExternal: Boolean;
        IsRationale: Boolean;
        Marker: string;      { rationale node: NOTE, WHY ... }
        MarkerClass: string; { rationale | work }
        NoteText: string;
        AnchorKind: string;
      end;
      TSite = record
        Confidence: TConfidence;
        Word: string;      { the index's own confidence word }
        Context: string;
        Line: Integer;
        Weight: Integer;   { the number of places this one stands for }
      end;
      TLink = record
        FromNode: Integer;
        ToNode: Integer;
        Relation: TRelation;
        Site: TSite;       { the strongest place, then the first; Weight = all of them }
      end;
      TSymbolRow = record
        Id: Int64;
        Parent: Int64;
        FileId: Int64;
        Kind: string;
        Caption: string;
        QName: string;
        Line: Integer;
        Span: Integer;
        Generics: string;
      end;
      TIndirectRow = record
        FromSymbol: Int64; { 0 = the file itself }
        FromFile: Int64;
        ToSymbol: Int64;
        Kind: string;
        Word: string;
        Line: Integer;
      end;
    var
      FOptions: TGraphifyOptions;
      FRoot: string;
      FProject: string;
      FFingerprint: string;
      FNewestSource: string;
      FNodes: TList<TNode>;
      FLinks: TList<TLink>;
      FLinkAt: TDictionary<UInt64, Integer>;
      FIds: TDictionary<string, Integer>;       { id -> the next suffix to try }
      FFileNode: TDictionary<Int64, Integer>;
      FPathNode: TDictionary<string, Integer>;  { lower-case full path -> file node }
      FUnitName: TDictionary<Int64, string>;
      FSymbolNode: TDictionary<Int64, Integer>; { exported symbol -> its node }
      FParent: TDictionary<Int64, Int64>;
      FSymbolFile: TDictionary<Int64, Int64>;
      FKnownNames: TDictionary<string, Boolean>;
      FExternal: TDictionary<string, Integer>;
      FIndirect: TList<TIndirectRow>;
      FNodeOrder: TArray<Integer>;
      FLinkOrder: TArray<Integer>;
      FOutsideRoot: Integer;
      FUnresolvedUses: Integer;
      FUnresolvedAncestors: Integer;
      FUnresolvedCalls: Integer;
      FLibraryCalls: Integer;
      FSelfLinks: Integer;
      FRationaleCount: Integer;
      FWorkCount: Integer;
      FDocCounts: string;   { graph --with-docs: TDocLinks.CountsJson; '' = no documents asked }
    function NewId(const pText: string): string;
    function AddNode(const pNode: TNode): Integer;
    function ExternalNode(const pName, pKind: string): Integer;
    function NodeOfSymbol(pSymbol: Int64): Integer;
    function NodeOfFile(pFile: Int64): Integer;
    function NodeOfPath(const pPath: string): Integer;
    function RelativePath(const pPath: string): string;
    function IsExported(const pRow: TSymbolRow; pBound: TDictionary<Int64, Boolean>): Boolean;
    class function SiteAt(pLine: Integer; const pWord: string; pConfidence: TConfidence = gcExtracted; const pContext: string = '';
      pWeight: Integer = 1): TSite; static;
    class function Outranks(const pSite, pKnown: TSite): Boolean; static;
    procedure AddLink(pFrom: Integer; pTo: Integer; pRelation: TRelation; const pSite: TSite);
    procedure LoadFiles(pQuery: TFDQuery);
    procedure LoadIndirect(pQuery: TFDQuery);
    procedure LoadSymbols(pQuery: TFDQuery);
    procedure NameFileNode(const pRow: TSymbolRow);
    procedure AddSymbolNodes(pRows: TList<TSymbolRow>);
    procedure LinkToOwner(const pRow: TSymbolRow);
    procedure LoadUses(pQuery: TFDQuery);
    procedure LoadHeritage(pQuery: TFDQuery);
    procedure LoadCalls(pQuery: TFDQuery);
    procedure LinkIndirect;
    procedure LoadDocuments(pConn: TFDConnection);
    procedure LoadDocLinks;
    procedure LoadRationale(pConn: TFDConnection);
    procedure SelectAndSort;
    function HeaderJson: string;
    function CommunityOf(const pNode: TNode): Integer;
    function NodeJson(const pNode: TNode): string;
    function LinkJson(const pLink: TLink): string;
  public
    /// <summary>Reads the index.</summary>
    /// <param name="pDbPath">An existing index of the current schema; opened read-only.</param>
    /// <param name="pOptions">Level, root, filter and members.</param>
    /// <remarks>
    /// FireDAC raises when the file is not a drag-lint index.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.Graph.WriteGraphify (DRagLint.CLI.Graph.pas)</para>
    /// <para>Calls: DRagLint.Report.Graphify.TGraphifyExport.LinkIndirect, DRagLint.Report.Graphify.TGraphifyExport.LoadCalls, DRagLint.Report.Graphify.TGraphifyExport.LoadDocLinks, DRagLint.Report.Graphify.TGraphifyExport.LoadDocuments, DRagLint.Report.Graphify.TGraphifyExport.LoadFiles, DRagLint.Report.Graphify.TGraphifyExport.LoadHeritage, DRagLint.Report.Graphify.TGraphifyExport.LoadIndirect, DRagLint.Report.Graphify.TGraphifyExport.LoadRationale, DRagLint.Report.Graphify.TGraphifyExport.LoadSymbols, DRagLint.Report.Graphify.TGraphifyExport.LoadUses, DRagLint.Report.Graphify.TGraphifyExport.SelectAndSort, DRagLint.Storage.FileMembership.ConnectReadOnly, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TList.Create/0</para>
    /// <para>constructor</para>
    /// <seealso cref="DRagLint.Report.Graphify.TGraphifyExport.LinkIndirect"/>
    /// <seealso cref="DRagLint.Report.Graphify.TGraphifyExport.LoadCalls"/>
    /// <seealso cref="DRagLint.Report.Graphify.TGraphifyExport.LoadDocLinks"/>
    /// <seealso cref="DRagLint.Report.Graphify.TGraphifyExport.LoadDocuments"/>
    /// <seealso cref="DRagLint.Report.Graphify.TGraphifyExport.LoadFiles"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create(const pDbPath: string; const pOptions: TGraphifyOptions);
    /// <summary>Frees the nodes and links.</summary>
    destructor Destroy; override;
    /// <summary>The document: a node-link JSON object, one node or link per line, pure ASCII.</summary>
    /// <param name="pEmit">Receives the pieces in document order.</param>
    /// <remarks>
    /// Repeatable: every call emits the same text, so it serves as a TTextSource.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.Graph.RenderedDocument (DRagLint.CLI.Graph.pas)</para>
    /// <para>Calls: DRagLint.Report.Graphify.TGraphifyExport.HeaderJson, DRagLint.Report.Graphify.TGraphifyExport.LinkJson, DRagLint.Report.Graphify.TGraphifyExport.NodeJson, pEmit, System.Generics.Collections.TList.GetItem</para>
    /// <seealso cref="DRagLint.Report.Graphify.TGraphifyExport.HeaderJson"/>
    /// <seealso cref="DRagLint.Report.Graphify.TGraphifyExport.LinkJson"/>
    /// <seealso cref="DRagLint.Report.Graphify.TGraphifyExport.NodeJson"/>
    /// <seealso cref="System.Generics.Collections.TList.GetItem"/>
    /// <seealso cref="DRagLint.Report.Graphify.TGraphifyExport.AddLink"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure RenderTo(const pEmit: TTextEmit);
    /// <summary>What was written and what has no link, for stderr.</summary>
    /// <returns>One or two lines without a final line end.</returns>
    function Summary: string;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.DateUtils,
  System.Hash,
  System.IOUtils,
  System.StrUtils,
  System.Character,
  System.Generics.Defaults,
  System.Math,
  FireDAC.Stan.Param,
  FireDAC.DApt,
  DRagLint.Core.Model,
  DRagLint.Graph.Rationale,
  DRagLint.Index.CallSites,
  DRagLint.Query.TextNodes,
  DRagLint.Report.HealthStore,
  DRagLint.Storage.FileMembership;

const
  SCHEMA_VERSION = 1;
  ROW_END = #10;
  CAPTION_MAX = 80;
  ELLIPSIS = '...';
  ID_BITS = 30;
  RELATION_BITS = 4;
  FIRST_SUFFIX = 2;
  LAST_ASCII = #126;
  RELATION_NAMES: array[0..7] of string = ('imports', 'inherits', 'contains', 'method', 'case_of', 'calls', 'references',
    'rationale_for');
  CONFIDENCE_NAMES: array[0..2] of string = ('AMBIGUOUS', 'INFERRED', 'EXTRACTED');
  UNIT_KINDS: array[0..3] of string = ('unit', 'program', 'package', 'library');
  CLASS_KINDS: array[0..2] of string = ('class', 'interface', 'record');
  TYPE_KINDS: array[0..5] of string = ('class', 'interface', 'record', 'enum', 'type', 'classref');
  ROUTINE_KINDS: array[0..6] of string = ('procedure', 'function', 'method', 'constructor', 'destructor', 'initialization',
    'finalization');
  MEMBER_KINDS: array[0..1] of string = ('field', 'property');
  DFM_KINDS: array[0..1] of string = ('form', 'component');
  PASCAL_EXTENSIONS: array[0..3] of string = ('.pas', '.dpr', '.dpk', '.inc');
  CODE_EXTENSIONS: array[0..3] of string = ('.dfm', '.fmx', '.sql', '.dproj');
  KIND_ENUM_VALUE = 'enum_value';
  KIND_FILE = 'file';
  KIND_DFM_EVENT = 'dfm-event';
  WORD_CERTAIN = 'certain';
  WORD_RESOLVED = 'resolved';
  WORD_NAME_ONLY = 'name-only';
  WORD_EXTERNAL = 'external';
  WORD_QUALIFIED = 'qualified-name';
  WORD_UNIQUE = 'unique-name';
  CONTEXT_MENTIONS = 'mentions';
  { What marks a version-control root; in a git worktree .git is a file. }
  VCS_MARKERS: array[0..2] of string = ('.git', '.hg', '.svn');
  FILES_SQL = 'SELECT id, path, sha256, mtime_unix FROM files ORDER BY path COLLATE NOCASE, path';
  INDIRECT_SQL = 'SELECT i.target_symbol_id, i.kind, i.confidence, COALESCE(r.start_line, i.bind_line), ' +
    'COALESCE(i.caller_symbol_id, CASE WHEN i.kind = ''' + KIND_DFM_EVENT + ''' THEN (SELECT o.symbol_id FROM dfm_objects o ' +
    'WHERE o.file_id = i.bind_file_id AND o.symbol_id IS NOT NULL AND i.bind_line BETWEEN o.start_line AND o.end_line ' +
    'ORDER BY o.depth DESC, o.ordinal DESC LIMIT 1) ELSE (SELECT b.enclosing_symbol_id FROM refs b ' +
    'WHERE b.file_id = i.bind_file_id AND b.start_line = i.bind_line AND b.enclosing_symbol_id IS NOT NULL ' +
    'ORDER BY b.start_col LIMIT 1) END, 0), i.bind_file_id FROM indirect_edges i LEFT JOIN refs r ON r.id = i.ref_id';
  SYMBOLS_SQL = 'SELECT s.id, COALESCE(s.parent_id, 0), s.file_id, s.kind, s.name, s.qualified_name, s.start_line, ' +
    's.end_line - s.start_line, COALESCE(s.generic_params, '''') FROM symbols s JOIN files f ON f.id = s.file_id ' +
    'WHERE s.kind NOT IN (''local_var'', ''param'') ' +
    'ORDER BY f.path COLLATE NOCASE, f.path, s.start_line, s.start_col, s.qualified_name, s.kind';
  USES_SQL = 'SELECT u.file_id, u.unit_name, COALESCE(u.target_file_id, 0), u.start_line FROM unit_uses u ' +
    'JOIN files f ON f.id = u.file_id ORDER BY LOWER(u.unit_name), u.unit_name, f.path, u.start_line';
  ANCESTORS_SQL = 'SELECT a.symbol_id, COALESCE(a.ancestor_symbol_id, 0), a.ancestor_name, s.start_line FROM type_ancestors a ' +
    'JOIN symbols s ON s.id = a.symbol_id JOIN files f ON f.id = s.file_id WHERE s.kind IN (''class'', ''interface'') ' +
    'AND COALESCE(s.is_helper, 0) = 0 ORDER BY LOWER(a.ancestor_name), a.ancestor_name, f.path, s.start_line, a.ordinal';
  CALLS_SQL = 'SELECT COALESCE(r.enclosing_symbol_id, 0), r.file_id, e.target_symbol_id, e.confidence, MIN(r.start_line), COUNT(*) ' +
    'FROM call_edges e JOIN refs r ON r.id = e.ref_id GROUP BY 1, 2, 3, 4';
  CALLS_WITHOUT_LINK_SQL = 'SELECT COUNT(*), COUNT(r.external_target) FROM refs r WHERE %s AND NOT EXISTS ' +
    '(SELECT 1 FROM call_edges e WHERE e.ref_id = r.id) AND %s';  { UnlinkedCallSql('r'), and ExternalRoutineOnlySql('r'): an intrinsic or a namespace has no routine to link, so it is neither unresolved nor library }

{ Runs pSql and calls pRow at each of its rows. }
procedure EachRow(pQuery: TFDQuery; const pSql: string; const pRow: TProc);
begin
  pQuery.Open(pSql);
  try
    while not pQuery.Eof do
    begin
      pRow();
      pQuery.Next;
    end;
  finally
    pQuery.Close;
  end;
end;

{ The node id of a path or name: lower case, every run of characters other than letters, digits and '_' made one '_', none at
  either end; 'node' when nothing is left. }
function GraphifyId(const pText: string): string;
begin
  var Text: TStringBuilder:= TStringBuilder.Create(Length(pText));
  try
    var Gap: Boolean:= False;
    for var Ch: Char in pText.ToLowerInvariant do
      if Ch.IsLetterOrDigit or (Ch = '_') then
      begin
        if Gap then Text.Append('_');
        Gap:= False;
        Text.Append(Ch);
      end
      else Gap:= True;
    Result:= Text.ToString.Trim(['_']);
  finally
    Text.Free;
  end;
  if Result = '' then Result:= 'node';
end;

{ pText as a JSON string. Non-ASCII is escaped, so the document is the same under every --output-encoding. }
function Quoted(const pText: string): string;
begin
  var Escaped: string:= JsonEscape(pText);
  Result:= '"';
  var Start: Integer:= 1;
  for var i: Integer:= 1 to Length(Escaped) do
    if Escaped[i] > LAST_ASCII then
    begin
      Result:= Result + Copy(Escaped, Start, i - Start) + Format('\u%.4x', [Ord(Escaped[i])]);
      Start:= i + 1;
    end;
  Result:= Result + Copy(Escaped, Start, MaxInt) + '"';
end;

{ One line of at most CAPTION_MAX characters. }
function ShortCaption(const pText: string): string;
begin
  Result:= string.Join(' ', pText.Split([' ', #9, #10, #13], TStringSplitOptions.ExcludeEmpty));
  if Length(Result) > CAPTION_MAX then Result:= Copy(Result, 1, CAPTION_MAX - Length(ELLIPSIS)) + ELLIPSIS;
end;

function IsPascalPath(const pPath: string): Boolean;
begin
  Result:= MatchText(ExtractFileExt(pPath), PASCAL_EXTENSIONS);
end;

{ The path part of a node id: without extension for Pascal source, with it for a form or a document beside the unit. }
function IdPath(const pPath: string): string;
begin
  Result:= if IsPascalPath(pPath) then ChangeFileExt(pPath, '') else pPath;
end;

{ The version-control root above the project file, else the project file's folder. An index without a project file starts
  from the common folder of its own files. }
function DefaultRoot(const pPaths: TArray<string>): string;
begin
  var Own: TList<string>:= TList<string>.Create;
  try
    Result:= '';
    for var Path: string in pPaths do
      if not InLibraryFolder(Path) then
      begin
        Own.Add(Path);
        if (Result = '') and MatchText(ExtractFileExt(Path), ['.dpr', '.dpk']) then Result:= ExtractFilePath(Path);
      end;
    if Result = '' then Result:= CommonFolder(Own);
  finally
    Own.Free;
  end;
  Result:= ExcludeTrailingPathDelimiter(Result);
  var Dir: string:= Result;
  while Dir <> '' do
  begin
    for var Marker: string in VCS_MARKERS do
      if TDirectory.Exists(TPath.Combine(Dir, Marker)) or TFile.Exists(TPath.Combine(Dir, Marker)) then Exit(Dir);
    var Up: string:= ExtractFileDir(Dir);
    if Up = Dir then Break;
    Dir:= Up;
  end;
end;

{ TGraphifyExport }

constructor TGraphifyExport.Create(const pDbPath: string; const pOptions: TGraphifyOptions);
begin
  inherited Create;
  FOptions:= pOptions;
  FProject:= TPath.GetFileNameWithoutExtension(pDbPath);
  FNodes:= TList<TNode>.Create;
  FLinks:= TList<TLink>.Create;
  FLinkAt:= TDictionary<UInt64, Integer>.Create;
  FIds:= TDictionary<string, Integer>.Create;
  FFileNode:= TDictionary<Int64, Integer>.Create;
  FPathNode:= TDictionary<string, Integer>.Create;
  FUnitName:= TDictionary<Int64, string>.Create;
  FSymbolNode:= TDictionary<Int64, Integer>.Create;
  FParent:= TDictionary<Int64, Int64>.Create;
  FSymbolFile:= TDictionary<Int64, Int64>.Create;
  FKnownNames:= TDictionary<string, Boolean>.Create;
  FExternal:= TDictionary<string, Integer>.Create;
  FIndirect:= TList<TIndirectRow>.Create;
  var Conn: TFDConnection:= TFDConnection.Create(nil);
  var Query: TFDQuery:= TFDQuery.Create(nil);
  try
    ConnectReadOnly(Conn, pDbPath);
    Query.Connection:= Conn;
    Query.FetchOptions.Unidirectional:= True;
    LoadFiles(Query);
    LoadIndirect(Query);
    LoadSymbols(Query);
    LoadUses(Query);
    LoadHeritage(Query);
    LoadCalls(Query);
    LinkIndirect;
    LoadDocuments(Conn);
    LoadDocLinks;
    if FOptions.Rationale then LoadRationale(Conn);
  finally
    Query.Free;
    Conn.Free;
  end;
  SelectAndSort;
end;

destructor TGraphifyExport.Destroy;
begin
  FIndirect.Free;
  FExternal.Free;
  FKnownNames.Free;
  FSymbolFile.Free;
  FParent.Free;
  FSymbolNode.Free;
  FUnitName.Free;
  FPathNode.Free;
  FFileNode.Free;
  FIds.Free;
  FLinkAt.Free;
  FLinks.Free;
  FNodes.Free;
  inherited Destroy;
end;

{ A free id: the recipe's, or with _2, _3 ... for overloads and for names that fold to one id. }
function TGraphifyExport.NewId(const pText: string): string;
begin
  var Base: string:= GraphifyId(pText);
  Result:= Base;
  var Next: Integer;
  if FIds.TryGetValue(Base, Next) then
  begin
    repeat
      Result:= Base + '_' + IntToStr(Next);
      Inc(Next);
    until not FIds.ContainsKey(Result);
    FIds[Base]:= Next;
  end;
  FIds.Add(Result, FIRST_SUFFIX);
end;

function TGraphifyExport.AddNode(const pNode: TNode): Integer;
begin
  FNodes.Add(pNode);
  Result:= FNodes.Count - 1;
end;

{ The stub of a library unit or class the index does not hold. }
function TGraphifyExport.ExternalNode(const pName, pKind: string): Integer;
begin
  var Key: string:= pKind + '|' + pName.ToLowerInvariant;
  if FExternal.TryGetValue(Key, Result) then Exit;
  var Node: TNode:= Default(TNode);
  Node.Id:= NewId(pName);
  Node.Caption:= pName;
  Node.QName:= pName;
  Node.Kind:= pKind;
  Node.IsExternal:= True;
  Result:= AddNode(Node);
  FExternal.Add(Key, Result);
end;

{ -1 = a file that came into the index after LoadFiles; AddLink leaves such ends out. }
function TGraphifyExport.NodeOfFile(pFile: Int64): Integer;
begin
  if not FFileNode.TryGetValue(pFile, Result) then Result:= -1;
end;

function TGraphifyExport.NodeOfPath(const pPath: string): Integer;
begin
  if not FPathNode.TryGetValue(pPath.ToLowerInvariant, Result) then Result:= -1;
end;

{ The node a symbol is drawn as: its own, else its nearest exported owner's, else its file's; -1 = not loaded. }
function TGraphifyExport.NodeOfSymbol(pSymbol: Int64): Integer;
begin
  var Symbol: Int64:= pSymbol;
  while Symbol <> 0 do
  begin
    if FSymbolNode.TryGetValue(Symbol, Result) then Exit;
    if not FParent.TryGetValue(Symbol, Symbol) then Break;
  end;
  var FileId: Int64;
  Result:= if FSymbolFile.TryGetValue(pSymbol, FileId) then NodeOfFile(FileId) else -1;
end;

function TGraphifyExport.RelativePath(const pPath: string): string;
begin
  Result:= pPath;
  var Prefix: string:= IncludeTrailingPathDelimiter(FRoot);
  if (FRoot <> '') and pPath.StartsWith(Prefix, True) then Result:= pPath.Substring(Length(Prefix))
  else Inc(FOutsideRoot);
  Result:= Result.Replace('\', '/');
end;

class function TGraphifyExport.SiteAt(pLine: Integer; const pWord: string; pConfidence: TConfidence; const pContext: string;
  pWeight: Integer): TSite;
begin
  Result.Confidence:= pConfidence;
  Result.Word:= pWord;
  Result.Context:= pContext;
  Result.Line:= pLine;
  Result.Weight:= pWeight;
end;

{ The strongest place speaks for a link, the first of them in the file; the context breaks a tie. }
class function TGraphifyExport.Outranks(const pSite, pKnown: TSite): Boolean;
begin
  if pSite.Confidence <> pKnown.Confidence then Exit(pSite.Confidence > pKnown.Confidence);
  if pSite.Line <> pKnown.Line then Exit(pSite.Line < pKnown.Line);
  Result:= CompareStr(pSite.Context, pKnown.Context) < 0;
end;

procedure TGraphifyExport.AddLink(pFrom: Integer; pTo: Integer; pRelation: TRelation; const pSite: TSite);
begin
  if (pFrom < 0) or (pTo < 0) then Exit;
  if pFrom = pTo then
  begin
    if FOptions.Level = glSymbol then Inc(FSelfLinks);
    Exit;
  end;
  var Key: UInt64:= (UInt64(pFrom) shl (ID_BITS + RELATION_BITS)) or (UInt64(pTo) shl RELATION_BITS) or UInt64(Ord(pRelation));
  var At: Integer;
  var Link: TLink;
  if FLinkAt.TryGetValue(Key, At) then
  begin
    Link:= FLinks[At];
    var Weight: Integer:= Link.Site.Weight + pSite.Weight;
    if Outranks(pSite, Link.Site) then Link.Site:= pSite;
    Link.Site.Weight:= Weight;
    FLinks[At]:= Link;
    Exit;
  end;
  Link.FromNode:= pFrom;
  Link.ToNode:= pTo;
  Link.Relation:= pRelation;
  Link.Site:= pSite;
  FLinks.Add(Link);
  FLinkAt.Add(Key, FLinks.Count - 1);
end;
procedure TGraphifyExport.LoadFiles(pQuery: TFDQuery);
begin
  var Ids: TList<Int64>:= TList<Int64>.Create;
  var Paths: TStringList:= TStringList.Create;
  var Hashes: TStringList:= TStringList.Create;
  try
    var Newest: Int64:= 0;
    EachRow(pQuery, FILES_SQL, procedure
      begin
        Ids.Add(pQuery.Fields[0].AsLargeInt);
        Paths.Add(pQuery.Fields[1].AsString);
        Hashes.Add(pQuery.Fields[2].AsString);
        Newest:= Max(Newest, pQuery.Fields[3].AsLargeInt);
      end);
    if Newest > 0 then FNewestSource:= DateToISO8601(UnixToDateTime(Newest));
    FRoot:= if FOptions.Root <> '' then ExcludeTrailingPathDelimiter(ExpandFileName(FOptions.Root))
      else DefaultRoot(Paths.ToStringArray);
    var Content: THashSHA2:= THashSHA2.Create;
    for var i: Integer:= 0 to Paths.Count - 1 do
    begin
      var Node: TNode:= Default(TNode);
      Node.Path:= RelativePath(Paths[i]);
      Content.Update(Node.Path.ToLowerInvariant + '=' + Hashes[i] + ROW_END);
      Node.Id:= NewId(IdPath(Node.Path));
      Node.Caption:= ExtractFileName(Paths[i]);
      Node.QName:= Node.Caption;
      Node.Kind:= KIND_FILE;
      Node.Line:= 1;
      Node.IsDocument:= not (IsPascalPath(Paths[i]) or MatchText(ExtractFileExt(Paths[i]), CODE_EXTENSIONS));
      var At: Integer:= AddNode(Node);
      FFileNode.Add(Ids[i], At);
      FPathNode.AddOrSetValue(Paths[i].ToLowerInvariant, At);
    end;
    FFingerprint:= Content.HashAsString;
  finally
    Hashes.Free;
    Paths.Free;
    Ids.Free;
  end;
end;

{ Before the symbols: a form or component becomes a node only when one of these rows starts at it. A row whose caller is
  not known starts where the routine was bound: the innermost form object, else the routine around that line, else the file. }
procedure TGraphifyExport.LoadIndirect(pQuery: TFDQuery);
begin
  EachRow(pQuery, INDIRECT_SQL, procedure
    begin
      var Row: TIndirectRow;
      Row.ToSymbol:= pQuery.Fields[0].AsLargeInt;
      Row.Kind:= pQuery.Fields[1].AsString;
      Row.Word:= pQuery.Fields[2].AsString;
      Row.Line:= pQuery.Fields[3].AsInteger;
      Row.FromSymbol:= pQuery.Fields[4].AsLargeInt;
      Row.FromFile:= pQuery.Fields[5].AsLargeInt;
      FIndirect.Add(Row);
    end);
end;

{ pBound = the symbols an indirect edge starts at. }
function TGraphifyExport.IsExported(const pRow: TSymbolRow; pBound: TDictionary<Int64, Boolean>): Boolean;
begin
  if (FOptions.Level = glUnit) or (pRow.Caption = '') then Exit(False);
  if MatchStr(pRow.Kind, MEMBER_KINDS) then Exit(FOptions.WithMembers);
  if MatchStr(pRow.Kind, DFM_KINDS) then Exit(pBound.ContainsKey(pRow.Id));
  Result:= MatchStr(pRow.Kind, TYPE_KINDS) or MatchStr(pRow.Kind, ROUTINE_KINDS) or (pRow.Kind = KIND_ENUM_VALUE);
end;

{ The unit symbol and its file are one node. }
procedure TGraphifyExport.NameFileNode(const pRow: TSymbolRow);
begin
  var At: Integer:= NodeOfFile(pRow.FileId);
  var Node: TNode:= FNodes[At];
  Node.Caption:= pRow.Caption;
  Node.QName:= pRow.QName;
  Node.Kind:= pRow.Kind;
  Node.Line:= pRow.Line;
  FNodes[At]:= Node;
  FSymbolNode.Add(pRow.Id, At);
  FUnitName.AddOrSetValue(pRow.FileId, pRow.QName);
  FKnownNames.AddOrSetValue(pRow.QName.ToLowerInvariant, True);
end;

procedure TGraphifyExport.LoadSymbols(pQuery: TFDQuery);
begin
  var Bound: TDictionary<Int64, Boolean>:= TDictionary<Int64, Boolean>.Create;
  var Rows: TList<TSymbolRow>:= TList<TSymbolRow>.Create;
  try
    for var Indirect: TIndirectRow in FIndirect do Bound.AddOrSetValue(Indirect.FromSymbol, True);
    EachRow(pQuery, SYMBOLS_SQL, procedure
      begin
        var Row: TSymbolRow;
        Row.Id:= pQuery.Fields[0].AsLargeInt;
        Row.Parent:= pQuery.Fields[1].AsLargeInt;
        Row.FileId:= pQuery.Fields[2].AsLargeInt;
        Row.Kind:= pQuery.Fields[3].AsString;
        Row.Caption:= pQuery.Fields[4].AsString;
        Row.QName:= pQuery.Fields[5].AsString;
        Row.Line:= pQuery.Fields[6].AsInteger;
        Row.Span:= pQuery.Fields[7].AsInteger;
        Row.Generics:= pQuery.Fields[8].AsString;
        if NodeOfFile(Row.FileId) < 0 then Exit;
        FParent.Add(Row.Id, Row.Parent);
        FSymbolFile.Add(Row.Id, Row.FileId);
        if MatchStr(Row.Kind, TYPE_KINDS) then FKnownNames.AddOrSetValue(Row.Caption.ToLowerInvariant, True);
        if MatchStr(Row.Kind, UNIT_KINDS) then NameFileNode(Row)
        else if IsExported(Row, Bound) then Rows.Add(Row);
      end);
    AddSymbolNodes(Rows);
  finally
    Rows.Free;
    Bound.Free;
  end;
end;

procedure TGraphifyExport.AddSymbolNodes(pRows: TList<TSymbolRow>);
begin
  { `TFoo = class;` has a row of its own: the widest declaration of one name in one file is the node of them all. }
  var Widest: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  try
    var Keys: TArray<string>;
    SetLength(Keys, pRows.Count);
    for var i: Integer:= 0 to pRows.Count - 1 do
    begin
      var Row: TSymbolRow:= pRows[i];
      Keys[i]:= if MatchStr(Row.Kind, CLASS_KINDS) then
        Format('%d|%s|%s', [Row.FileId, Row.QName.ToLowerInvariant, Row.Generics.ToLowerInvariant]) else '#' + IntToStr(i);
      var Best: Integer;
      if not Widest.TryGetValue(Keys[i], Best) or (Row.Span > pRows[Best].Span) then Widest.AddOrSetValue(Keys[i], i);
    end;
    for var i: Integer:= 0 to pRows.Count - 1 do
    begin
      if Widest[Keys[i]] <> i then Continue;
      var Row: TSymbolRow:= pRows[i];
      var Path: string:= FNodes[NodeOfFile(Row.FileId)].Path;
      var UnitName: string:= '';
      FUnitName.TryGetValue(Row.FileId, UnitName);
      var Node: TNode:= Default(TNode);
      Node.Id:= NewId(IdPath(Path) + '/' + (if (UnitName <> '') and Row.QName.StartsWith(UnitName + '.', True)
        then Row.QName.Substring(Length(UnitName) + 1) else Row.QName));
      Node.Caption:= Row.Caption;
      Node.QName:= Row.QName;
      Node.Path:= Path;
      Node.Kind:= Row.Kind;
      Node.Line:= Row.Line;
      FSymbolNode.Add(Row.Id, AddNode(Node));
    end;
    for var i: Integer:= 0 to pRows.Count - 1 do
      FSymbolNode.AddOrSetValue(pRows[i].Id, FSymbolNode[pRows[Widest[Keys[i]]].Id]);
    for var i: Integer:= 0 to pRows.Count - 1 do
      if Widest[Keys[i]] = i then LinkToOwner(pRows[i]);
  finally
    Widest.Free;
  end;
end;

procedure TGraphifyExport.LinkToOwner(const pRow: TSymbolRow);
begin
  var Owner: Integer:= if pRow.Parent = 0 then NodeOfFile(pRow.FileId) else NodeOfSymbol(pRow.Parent);
  var Relation: TRelation:= if pRow.Kind = KIND_ENUM_VALUE then grCaseOf
    else if MatchStr(pRow.Kind, ROUTINE_KINDS) and MatchStr(FNodes[Owner].Kind, CLASS_KINDS) then grMethod
    else grContains;
  AddLink(Owner, NodeOfSymbol(pRow.Id), Relation, SiteAt(pRow.Line, WORD_CERTAIN));
end;

procedure TGraphifyExport.LoadUses(pQuery: TFDQuery);
begin
  { By name, so that the spelling of an external unit does not depend on the row order. }
  EachRow(pQuery, USES_SQL, procedure
    begin
      var Name: string:= pQuery.Fields[1].AsString;
      var Target: Integer:= NodeOfFile(pQuery.Fields[2].AsLargeInt);
      var Word: string:= WORD_RESOLVED;
      if Target < 0 then
      begin
        Word:= WORD_EXTERNAL;
        if FKnownNames.ContainsKey(Name.ToLowerInvariant) then Inc(FUnresolvedUses) else Target:= ExternalNode(Name, 'unit');
      end;
      AddLink(NodeOfFile(pQuery.Fields[0].AsLargeInt), Target, grImports, SiteAt(pQuery.Fields[3].AsInteger, Word, gcExtracted, 'import'));
    end);
end;

procedure TGraphifyExport.LoadHeritage(pQuery: TFDQuery);
begin
  EachRow(pQuery, ANCESTORS_SQL, procedure
    begin
      var Target: Integer:= -1;
      var Word: string:= WORD_RESOLVED;
      if pQuery.Fields[1].AsLargeInt <> 0 then Target:= NodeOfSymbol(pQuery.Fields[1].AsLargeInt)
      else
      begin
        var Name: string:= pQuery.Fields[2].AsString.Split(['<'])[0].Trim;
        { An indexed type of that name exists: the index could not tell, so neither can this file. }
        if FKnownNames.ContainsKey(Name.Substring(Name.LastIndexOf('.') + 1).ToLowerInvariant) then Inc(FUnresolvedAncestors)
        else if FOptions.Level = glSymbol then Target:= ExternalNode(Name, 'class');
        Word:= WORD_EXTERNAL;
      end;
      AddLink(NodeOfSymbol(pQuery.Fields[0].AsLargeInt), Target, grInherits, SiteAt(pQuery.Fields[3].AsInteger, Word));
    end);
end;

procedure TGraphifyExport.LoadCalls(pQuery: TFDQuery);
begin
  EachRow(pQuery, CALLS_SQL, procedure
    begin
      var Caller: Integer:= if pQuery.Fields[0].AsLargeInt = 0 then NodeOfFile(pQuery.Fields[1].AsLargeInt)
        else NodeOfSymbol(pQuery.Fields[0].AsLargeInt);
      var Word: string:= pQuery.Fields[3].AsString;
      AddLink(Caller, NodeOfSymbol(pQuery.Fields[2].AsLargeInt), grCalls, SiteAt(pQuery.Fields[4].AsInteger, Word,
        (if Word = WORD_CERTAIN then gcExtracted else gcAmbiguous), 'call', pQuery.Fields[5].AsInteger));
    end);
  EachRow(pQuery, Format(CALLS_WITHOUT_LINK_SQL, [UnlinkedCallSql('r'), ExternalRoutineOnlySql('r')]), procedure
    begin
      FLibraryCalls:= pQuery.Fields[1].AsInteger;
      FUnresolvedCalls:= pQuery.Fields[0].AsInteger - FLibraryCalls;
    end);
end;

procedure TGraphifyExport.LinkIndirect;
begin
  for var Row: TIndirectRow in FIndirect do
  begin
    var Source: Integer:= if Row.FromSymbol <> 0 then NodeOfSymbol(Row.FromSymbol) else NodeOfFile(Row.FromFile);
    var IsForm: Boolean:= Row.Kind = KIND_DFM_EVENT;
    AddLink(Source, NodeOfSymbol(Row.ToSymbol), grReferences, SiteAt(Row.Line, Row.Word,
      (if IsForm then gcExtracted else gcInferred), (if IsForm then 'event' else Row.Kind)));
  end;
end;

procedure TGraphifyExport.LoadDocuments(pConn: TFDConnection);
begin
  var Texts: TArray<TGraphTextNode>;
  var Mentions: TArray<TGraphTextEdge>;
  LoadGraphTextNodes(pConn, '', Texts, Mentions);
  var TextNode: TArray<Integer>;
  SetLength(TextNode, Length(Texts));
  for var i: Integer:= 0 to High(Texts) do
  begin
    var Owner: Integer:= NodeOfPath(Texts[i].Path);
    TextNode[i]:= Owner;
    if (Owner < 0) or (FOptions.Level = glUnit) then Continue;
    var Node: TNode:= Default(TNode);
    Node.Path:= FNodes[Owner].Path;
    Node.Id:= NewId(Format('%s/l%d', [Node.Path, Texts[i].Line]));
    Node.Caption:= ShortCaption(Texts[i].Text);
    Node.QName:= Texts[i].Id;
    Node.Kind:= Texts[i].Kind;
    Node.Line:= Texts[i].Line;
    Node.IsDocument:= True;
    TextNode[i]:= AddNode(Node);
    AddLink(Owner, TextNode[i], grContains, SiteAt(Node.Line, WORD_CERTAIN));
  end;
  for var Mention: TGraphTextEdge in Mentions do
    AddLink(TextNode[Mention.FromIndex], NodeOfPath(Mention.ToPath), grReferences,
      SiteAt(Texts[Mention.FromIndex].Line, WORD_NAME_ONLY, gcInferred, Mention.Via));
end;

{ graph --with-docs: one document node per file, a section node per heading (symbol level only), and a references link
  from the node to the entity it names: its own node, else its owner's or its file's. }
procedure TGraphifyExport.LoadDocLinks;
begin
  if FOptions.Docs = nil then Exit;
  FDocCounts:= FOptions.Docs.CountsJson;
  var DocNode: TArray<Integer>;
  SetLength(DocNode, FOptions.Docs.Nodes.Count);
  for var i: Integer:= 0 to FOptions.Docs.Nodes.Count - 1 do
  begin
    var Doc: TDocNode:= FOptions.Docs.Nodes[i];
    if (Doc.Parent >= 0) and (FOptions.Level = glUnit) then
    begin
      DocNode[i]:= DocNode[Doc.Parent];
      Continue;
    end;
    var Node: TNode:= Default(TNode);
    Node.Path:= RelativePath(Doc.FullPath);
    Node.Id:= NewId(if Doc.Parent < 0 then Node.Path else Format('%s/l%d', [Node.Path, Doc.Line]));
    Node.Caption:= ShortCaption(Doc.Title);
    Node.QName:= Doc.Path + (if Doc.Line > 0 then '#L' + IntToStr(Doc.Line) else '');
    Node.Kind:= 'doc-' + Doc.Kind;
    Node.Line:= Doc.Line;
    Node.IsDocument:= True;
    DocNode[i]:= AddNode(Node);
    if Doc.Parent >= 0 then AddLink(DocNode[Doc.Parent], DocNode[i], grContains, SiteAt(Doc.Line, WORD_CERTAIN));
  end;
  for var Link: TDocLink in FOptions.Docs.Links do
  begin
    var Target: Integer:= NodeOfSymbol(Link.SymbolId);
    if Target < 0 then Target:= NodeOfFile(Link.FileId);
    var Certain: Boolean:= Link.Confidence = dcCertain;
    AddLink(DocNode[Link.FromNode], Target, grReferences, SiteAt(Link.Line, (if Certain then WORD_QUALIFIED else WORD_UNIQUE),
      (if Certain then gcExtracted else gcInferred), CONTEXT_MENTIONS, Link.Weight));
  end;
end;

{ 2.2 (G15): one node per note (file_type rationale), a rationale_for link to the symbol its comment is anchored to: its own
  node, else its nearest exported owner's, else its file's (at unit level always the file). Every link is EXTRACTED: the
  anchor is a stored fact of the index. }
procedure TGraphifyExport.LoadRationale(pConn: TFDConnection);
begin
  var CapNote: string;
  var Notes: TRationaleNotes:= LoadRationaleNotes(pConn, FOptions.RationaleMask, FOptions.RationaleMax, CapNote);
  if CapNote <> '' then Writeln(ErrOutput, CapNote);
  for var Note: TRationaleNote in Notes do
  begin
    var Target: Integer:= if Note.AnchorSymbol <> 0 then NodeOfSymbol(Note.AnchorSymbol) else -1;
    if Target < 0 then Target:= NodeOfFile(Note.FileId);
    if Target < 0 then Continue;
    var Node: TNode:= Default(TNode);
    Node.Path:= FNodes[Target].Path;
    Node.Id:= NewId(Format('%s/rationale/l%d', [Node.Path, Note.Line]));
    Node.Caption:= ShortCaption(Note.Text);
    Node.QName:= FNodes[Target].QName;
    Node.Kind:= 'rationale';
    Node.Line:= Note.Line;
    Node.IsRationale:= True;
    Node.Marker:= Note.Marker;
    Node.MarkerClass:= Note.MarkerClass;
    Node.NoteText:= Note.Text;
    Node.AnchorKind:= Note.AnchorKind;
    var At: Integer:= AddNode(Node);
    AddLink(At, Target, grRationaleFor, SiteAt(Note.Line, WORD_CERTAIN));
    if Note.MarkerClass = 'work' then Inc(FWorkCount) else Inc(FRationaleCount);
  end;
end;

{ Applies the name filter, then fixes the order: nodes by id, links by the ids of their ends and the relation. }
procedure TGraphifyExport.SelectAndSort;
begin
  var Wanted: string:= FOptions.NameFilter.ToLowerInvariant;
  var Hit, Keep: TArray<Boolean>;
  SetLength(Hit, FNodes.Count);
  for var i: Integer:= 0 to FNodes.Count - 1 do
    Hit[i]:= (Wanted = '') or FNodes[i].Path.ToLowerInvariant.Contains(Wanted) or FNodes[i].QName.ToLowerInvariant.Contains(Wanted);
  Keep:= Copy(Hit);
  var Links: TList<Integer>:= TList<Integer>.Create;
  var Nodes: TList<Integer>:= TList<Integer>.Create;
  try
    for var i: Integer:= 0 to FLinks.Count - 1 do
      if Hit[FLinks[i].FromNode] or Hit[FLinks[i].ToNode] then
      begin
        Links.Add(i);
        Keep[FLinks[i].FromNode]:= True;
        Keep[FLinks[i].ToNode]:= True;
      end;
    for var i: Integer:= 0 to FNodes.Count - 1 do
      if Keep[i] then Nodes.Add(i);
    Nodes.Sort(TComparer<Integer>.Construct(function(const pLeft, pRight: Integer): Integer
      begin
        Result:= CompareStr(FNodes[pLeft].Id, FNodes[pRight].Id);
      end));
    var Rank: TArray<Integer>;
    SetLength(Rank, FNodes.Count);
    for var i: Integer:= 0 to Nodes.Count - 1 do Rank[Nodes[i]]:= i;
    Links.Sort(TComparer<Integer>.Construct(function(const pLeft, pRight: Integer): Integer
      begin
        Result:= Rank[FLinks[pLeft].FromNode] - Rank[FLinks[pRight].FromNode];
        if Result = 0 then Result:= Rank[FLinks[pLeft].ToNode] - Rank[FLinks[pRight].ToNode];
        if Result = 0 then Result:= Ord(FLinks[pLeft].Relation) - Ord(FLinks[pRight].Relation);
      end));
    FNodeOrder:= Nodes.ToArray;
    FLinkOrder:= Links.ToArray;
  finally
    Nodes.Free;
    Links.Free;
  end;
end;

function TGraphifyExport.HeaderJson: string;
begin
  var Counts: TArray<Integer>;
  SetLength(Counts, Length(RELATION_NAMES));
  for var At: Integer in FLinkOrder do Inc(Counts[Ord(FLinks[At].Relation)]);
  var Relations: TArray<string>;
  for var i: Integer:= 0 to High(RELATION_NAMES) - (if FRationaleCount + FWorkCount = 0 then 1 else 0) do Relations:= Relations + [Format('"%s":%d', [RELATION_NAMES[i], Counts[i]])];
  var IsUnit: Boolean:= FOptions.Level = glUnit;
  Result:= Format('{"schema_version":%d,"drag_lint":{"format":"drag-lint.graphify/1","project":%s,"level":"%s","filter":%s,' +
    '"newest_source":%s,"fingerprint":"%s","node_count":%d,"link_count":%d,"relations":{%s},',
    [SCHEMA_VERSION, Quoted(FProject), (if IsUnit then 'unit' else 'symbol'), Quoted(FOptions.NameFilter),
    Quoted(FNewestSource), FFingerprint, Length(FNodeOrder), Length(FLinkOrder), string.Join(',', Relations)]) +
    '"confidence":{"EXTRACTED":"a resolved fact of the index",' +
    '"INFERRED":"bound through an event, a callback or a method pointer, or named in a document",' +
    '"AMBIGUOUS":"a call with more than one candidate; this is the one the index kept"},"dropped_kinds":[' +
    (if IsUnit then '"type","routine","enum_value",' else '') +
    (if FOptions.WithMembers and not IsUnit then '' else '"field","property",') + '"local_var","param","const","var"],' +
    (if FDocCounts = '' then '' else '"doc_links":' + FDocCounts + ',') +
    (if FRationaleCount + FWorkCount = 0 then '' else Format('"rationale":{"rationale":%d,"work":%d},', [FRationaleCount, FWorkCount])) +
    Format('"no_link":{"unresolved_calls":%d,"library_calls":%d,"unresolved_uses":%d,"unresolved_ancestors":%d}}}',
    [FUnresolvedCalls, FLibraryCalls, FUnresolvedUses, FUnresolvedAncestors]);
end;

function TGraphifyExport.NodeJson(const pNode: TNode): string;
begin
  Result:= '{"id":' + Quoted(pNode.Id) + ',"label":' + Quoted(pNode.Caption) + ',"file_type":"' +
    (if pNode.IsRationale then 'rationale' else if pNode.IsDocument then 'document' else 'code') + '","source_file":' + Quoted(pNode.Path) +
    (if pNode.Line > 0 then ',"source_location":"L' + IntToStr(pNode.Line) + '"' else '') +
    (if pNode.IsExternal then ',"external":true,"pascal_external":true' else '') +
    ',"dl_kind":' + Quoted(pNode.Kind) + ',"dl_qname":' + Quoted(pNode.QName) +
    (if pNode.IsRationale then ',"dl_marker":' + Quoted(pNode.Marker) + ',"dl_marker_class":' + Quoted(pNode.MarkerClass) +
      ',"dl_text":' + Quoted(pNode.NoteText) + ',"dl_anchor":' + Quoted(pNode.AnchorKind) else '') +
    (if FOptions.Communities = nil then '' else ',"community":' + IntToStr(CommunityOf(pNode))) + '}';
end;

{ The community of the unit a node lies in; -1 = none (see TGraphifyOptions.Communities). }
function TGraphifyExport.CommunityOf(const pNode: TNode): Integer;
begin
  if (pNode.IsDocument or pNode.IsExternal or not FOptions.Communities.TryGetValue(ChangeFileExt(ExtractFileName(pNode.Path.Replace('/', '\')), '').ToLowerInvariant, Result)) then
    Result:= -1;
end;

{ dl_qname = the qualified name of the target. }
function TGraphifyExport.LinkJson(const pLink: TLink): string;
begin
  Result:= '{"source":' + Quoted(FNodes[pLink.FromNode].Id) + ',"target":' + Quoted(FNodes[pLink.ToNode].Id) +
    ',"relation":"' + RELATION_NAMES[Ord(pLink.Relation)] + '","confidence":"' + CONFIDENCE_NAMES[Ord(pLink.Site.Confidence)] +
    '","source_file":' + Quoted(FNodes[pLink.FromNode].Path) + (if pLink.Site.Line > 0 then ',"source_location":"L' + IntToStr(pLink.Site.Line) + '"' else '') +
    (if pLink.Site.Context <> '' then ',"context":' + Quoted(pLink.Site.Context) else '') + ',"weight":' + IntToStr(pLink.Site.Weight) +
    ',"dl_confidence":' + Quoted(pLink.Site.Word) + ',"dl_qname":' + Quoted(FNodes[pLink.ToNode].QName) + '}';
end;

procedure TGraphifyExport.RenderTo(const pEmit: TTextEmit);
begin
  pEmit('{"directed":false,"multigraph":false,"graph":' + HeaderJson + ',' + ROW_END + '"nodes":[');
  for var i: Integer:= 0 to High(FNodeOrder) do
    pEmit((if i = 0 then ROW_END else ',' + ROW_END) + NodeJson(FNodes[FNodeOrder[i]]));
  pEmit(ROW_END + '],' + ROW_END + '"links":[');
  for var i: Integer:= 0 to High(FLinkOrder) do
    pEmit((if i = 0 then ROW_END else ',' + ROW_END) + LinkJson(FLinks[FLinkOrder[i]]));
  pEmit(ROW_END + '],' + ROW_END + '"hyperedges":[]}' + ROW_END);
end;

function TGraphifyExport.Summary: string;
begin
  Result:= Format('graphify: %d node(s), %d link(s); no link for %d unresolved call(s), %d library call(s), %d unresolved use(s), ' +
    '%d unresolved ancestor(s), %d link(s) from a node to itself', [Length(FNodeOrder), Length(FLinkOrder), FUnresolvedCalls,
    FLibraryCalls, FUnresolvedUses, FUnresolvedAncestors, FSelfLinks]);
  if FOutsideRoot > 0 then
    Result:= Result + sLineBreak + Format('WARNING: %d file(s) lie outside the root %s and keep their full path (see --root)',
      [FOutsideRoot, FRoot]);
end;

end.
