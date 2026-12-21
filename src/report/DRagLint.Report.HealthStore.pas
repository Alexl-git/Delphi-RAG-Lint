unit DRagLint.Report.HealthStore;

{ drag-lint 1.69 (lane CHART-REPORT) -- loads the call graph `drag-lint report` analyses (DRagLint.Report.Health) from
  a project index, read-only, and tells own code from library stubs.

  OWN CODE = the units the project file names: every `uses X` of a .dpr/.dpk that the index resolved to a file
  (unit_uses section 'program', target_file_id set), with or without an `in 'path'` clause (1.70 row (e): YADF names
  its units bare and counted 1 own file), plus the project file itself -- Delphi's own definition of a project
  member; a unit the project file does not name (RTL, VCL, DevExpress, Spring4D, ...) is library. A file under a "Program Files" folder
  (EurekaLog's units are listed in a .dpr) or a vendored-source folder (third_party, thirdparty, vendor: drag-lint's
  own tree-sitter binding) is library even when the project file names it. An index without a project file (a
  directory index) falls back to: own = every file outside those folders. }

interface

uses
  System.Generics.Collections,
  DRagLint.Graph.Community;

const
  /// <summary>Files a project file names in its uses clause, as the index resolved them (an `in 'path'` clause is
  /// not required), and the project files themselves; column fid. No rows = an index without a project file.</summary>
  PROJECT_MEMBERS_SQL = 'SELECT target_file_id AS fid FROM unit_uses WHERE section = ''program'' ' +
    'AND target_file_id IS NOT NULL UNION SELECT file_id FROM unit_uses WHERE section = ''program''';

/// <summary>Whether a path lies under an installed-library or a vendored-source folder.</summary>
/// <param name="pPath">Full path.</param>
/// <returns>True for library code, which is never the project's own.</returns>
function InLibraryFolder(const pPath: string): Boolean;

/// <summary>The longest common folder of some files.</summary>
/// <param name="pPaths">Full paths; compared without case.</param>
/// <returns>The folder with a trailing backslash; '' when they share none.</returns>
function CommonFolder(const pPaths: TList<string>): string;

/// <summary>`drag-lint report`: loads, analyses and formats the codebase health summary.</summary>
/// <param name="pDbPath">The project index; '' or missing = exit 2.</param>
/// <param name="pTop">Rows per section; below 1 = HEALTH_DEFAULT_TOP.</param>
/// <param name="pFormat">text, json or dot ('' = text); anything else = exit 2.</param>
/// <param name="pText">The formatted report (empty on exit 2).</param>
/// <param name="pError">The usage error (empty on exit 0).</param>
/// <param name="pCommunities">The unit communities of the same index for the text and JSON section; Computed = False (the
/// default) leaves the section out, and with it the isolated units, the questions to ask next and the key paths.</param>
/// <param name="pCycleGroups">Cycle groups of units in the index (the cycles verb); above 0 adds the cycles question.</param>
/// <returns>0 = report built; 2 = usage error (no --db, file missing, bad --format).</returns>
function RunHealthReport(const pDbPath: string; pTop: Integer; const pFormat: string; out pText: string;
  out pError: string; const pCommunities: TCommunityResult; pCycleGroups: Integer): Integer; overload;

/// <summary>drag-lint report without the communities section.</summary>
/// <param name="pDbPath">The project index.</param>
/// <param name="pTop">Rows per section.</param>
/// <param name="pFormat">text, json or dot.</param>
/// <param name="pText">The formatted report.</param>
/// <param name="pError">The usage error.</param>
/// <returns>As the overload with communities.</returns>
function RunHealthReport(const pDbPath: string; pTop: Integer; const pFormat: string; out pText: string;
  out pError: string): Integer; overload;

implementation

uses
  DRagLint.Report.Health,
  System.SysUtils,
  System.IOUtils,
  FireDAC.Comp.Client,
  FireDAC.Stan.Param,
  DRagLint.Storage.FileMembership;

const
  /// <summary>Every routine (the call-graph node kinds), in id order.</summary>
  NODES_SQL = 'SELECT s.id, s.qualified_name, s.file_id, s.start_line FROM symbols s WHERE s.kind IN (''function'', ' +
    '''procedure'', ''method'', ''constructor'', ''destructor'', ''initialization'', ''finalization'') ORDER BY s.id';
  /// <summary>Distinct caller -> callee pairs with their first call line.</summary>
  EDGES_SQL = 'SELECT r.enclosing_symbol_id, e.target_symbol_id, MIN(r.start_line) FROM call_edges e ' +
    'JOIN refs r ON r.id = e.ref_id WHERE r.enclosing_symbol_id IS NOT NULL GROUP BY 1, 2';
  /// <summary>Call sites whose target is outside the index, per file.</summary>
  EXTERNAL_SQL = 'SELECT file_id, COUNT(*) FROM refs WHERE kind = ''call'' AND external_target IS NOT NULL ' +
    'AND (external_kind IS NULL OR external_kind NOT IN (''intrinsic'', ''namespace'')) ' + { 2.2 EXTRNREAD: no library behind either }
    'GROUP BY file_id';
  /// <summary>Library markers in a lower-case path: an installed library, or vendored third-party source.</summary>
  LIBRARY_MARKERS: array[0..3] of string = ('\program files', '\third_party\', '\thirdparty\', '\vendor\');
  /// <summary>Scope phrase: project-file members.</summary>
  RULE_MEMBERS = 'units the project file names (uses), outside Program Files / third_party / vendor';
  /// <summary>Scope phrase: directory index fallback.</summary>
  RULE_DIRECTORY = 'no project file in the index: every file outside Program Files / third_party / vendor';
  /// <summary>Cluster name of the root folder itself.</summary>
  ROOT_CLUSTER = '.';

function InLibraryFolder(const pPath: string): Boolean;
var
  Lower, Marker: string;
begin
  Lower:= LowerCase(pPath);
  for Marker in LIBRARY_MARKERS do
    if Lower.Contains(Marker) then Exit(True);
  Result:= False;
end;

function CommonFolder(const pPaths: TList<string>): string;
var
  P, Dir, Parent: string;
  First: Boolean;
begin
  Result:= '';
  First:= True;
  for P in pPaths do
  begin
    Dir:= IncludeTrailingPathDelimiter(ExtractFilePath(P));
    if First then
    begin
      Result:= Dir;
      First:= False;
    end;
    while (Result <> '') and not Dir.StartsWith(Result, True) do
    begin
      Parent:= ExtractFilePath(ExcludeTrailingPathDelimiter(Result));
      Result:= if (Parent = '') or (Parent = Result) then '' else Parent;
    end;
  end;
end;

/// <summary>The folder of pPath relative to pRoot; ROOT_CLUSTER for the root itself.</summary>
function ClusterOf(const pPath, pRoot: string): string;
var
  Dir: string;
begin
  Dir:= ExcludeTrailingPathDelimiter(ExtractFilePath(pPath));
  if (pRoot <> '') and (Dir + PathDelim).StartsWith(pRoot, True) then
    Dir:= Copy(Dir, Length(pRoot) + 1, MaxInt);
  Result:= if Dir = '' then ROOT_CLUSTER else Dir;
end;

/// <summary>Loads the own routines, the distinct own->own resolved calls and the library-stub counts.</summary>
/// <param name="pDbPath">An existing project index (.sqlite); opened read-only.</param>
/// <returns>The input for AnalyzeHealth: nodes = routines (function, procedure, method, constructor, destructor,
/// initialization, finalization) of own files; edges = distinct (enclosing routine, call_edges target) pairs with
/// both ends own and different, the first call line kept; Excluded counts what was cut.</returns>
/// <exception cref="Exception">Raised by FireDAC when the file is not a drag-lint index.</exception>
/// <remarks>Never writes to the DB.</remarks>
function LoadHealthInput(const pDbPath: string): THealthInput;
var
  Conn: TFDConnection;
  Q: TFDQuery;
  Paths: TDictionary<Int64, string>;
  Members: TDictionary<Int64, Boolean>;
  Own: TDictionary<Int64, Boolean>;
  OwnPaths: TList<string>;
  Routine: TDictionary<Int64, Boolean>;
  NodeIx: TDictionary<Int64, Integer>;
  Nodes: TList<THealthNode>;
  Edges: TList<THealthEdge>;
  Node: THealthNode;
  Edge: THealthEdge;
  FileId, A, B: Int64;
  FilePath: string;
  UseMembers: Boolean;
begin
  Result:= Default(THealthInput);
  Conn:= TFDConnection.Create(nil);
  Q:= TFDQuery.Create(nil);
  Paths:= TDictionary<Int64, string>.Create;
  Members:= TDictionary<Int64, Boolean>.Create;
  Own:= TDictionary<Int64, Boolean>.Create;
  OwnPaths:= TList<string>.Create;
  Routine:= TDictionary<Int64, Boolean>.Create;
  NodeIx:= TDictionary<Int64, Integer>.Create;
  Nodes:= TList<THealthNode>.Create;
  Edges:= TList<THealthEdge>.Create;
  try
    ConnectReadOnly(Conn, pDbPath);
    Q.Connection:= Conn;

    Q.Open('SELECT id, path FROM files WHERE language <> ''dfm'' AND language <> ''markdown''');
    while not Q.Eof do
    begin
      Paths.AddOrSetValue(Q.Fields[0].AsLargeInt, Q.Fields[1].AsString);
      Q.Next;
    end;
    Q.Close;

    Q.Open(PROJECT_MEMBERS_SQL);
    while not Q.Eof do
    begin
      Members.AddOrSetValue(Q.Fields[0].AsLargeInt, True);
      Q.Next;
    end;
    Q.Close;

    UseMembers:= Members.Count > 0;
    Result.ScopeRule:= if UseMembers then RULE_MEMBERS else RULE_DIRECTORY;
    for FileId in Paths.Keys do
    begin
      FilePath:= Paths[FileId];
      if (not InLibraryFolder(FilePath)) and ((not UseMembers) or Members.ContainsKey(FileId)) then
      begin
        Own.Add(FileId, True);
        OwnPaths.Add(FilePath);
      end
      else
        Inc(Result.Excluded.LibraryFiles);
    end;
    OwnPaths.Sort;
    Result.OwnFiles:= Integer(Own.Count); // at most the files of one index  // dl:ok nativeint-truncation@fee9 -- REVIEWED 2026-12-21 v210 INTLINT: a list/collection Count of an in-memory structure, far below MaxInt; the narrowing cannot truncate here
    Result.Root:= CommonFolder(OwnPaths);

    Q.Open(NODES_SQL);
    while not Q.Eof do
    begin
      FileId:= Q.Fields[2].AsLargeInt;
      A:= Q.Fields[0].AsLargeInt;
      if Own.ContainsKey(FileId) then
      begin
        Node:= Default(THealthNode);
        Node.Id:= A;
        Node.QName:= Q.Fields[1].AsString;
        Node.Path:= Paths[FileId];
        Node.UnitName:= ChangeFileExt(ExtractFileName(Node.Path), '');
        Node.Cluster:= ClusterOf(Node.Path, Result.Root);
        Node.Line:= Q.Fields[3].AsInteger;
        NodeIx.Add(A, Nodes.Count);
        Nodes.Add(Node);
      end
      else if Paths.ContainsKey(FileId) then
      begin
        Routine.Add(A, True);
        Inc(Result.Excluded.LibraryRoutines);
      end;
      Q.Next;
    end;
    Q.Close;

    Q.Open(EDGES_SQL);
    while not Q.Eof do
    begin
      A:= Q.Fields[0].AsLargeInt;
      B:= Q.Fields[1].AsLargeInt;
      if NodeIx.ContainsKey(A) then
      begin
        if NodeIx.ContainsKey(B) and (A <> B) then
        begin
          Edge.FromId:= A;
          Edge.ToId:= B;
          Edge.Line:= Q.Fields[2].AsInteger;
          Edges.Add(Edge);
        end
        else if Routine.ContainsKey(B) then
          Inc(Result.Excluded.CallsIntoLibrary);
      end;
      Q.Next;
    end;
    Q.Close;

    Q.Open(EXTERNAL_SQL);
    while not Q.Eof do
    begin
      if Own.ContainsKey(Q.Fields[0].AsLargeInt) then Inc(Result.Excluded.ExternalCalls, Q.Fields[1].AsInteger);
      Q.Next;
    end;
    Q.Close;

    Result.Nodes:= Nodes.ToArray;
    Result.Edges:= Edges.ToArray;
  finally
    Edges.Free;
    Nodes.Free;
    NodeIx.Free;
    Routine.Free;
    OwnPaths.Free;
    Own.Free;
    Members.Free;
    Paths.Free;
    Q.Free;
    Conn.Free;
  end;
end;

function RunHealthReport(const pDbPath: string; pTop: Integer; const pFormat: string; out pText: string;
  out pError: string): Integer;
begin
  Result:= RunHealthReport(pDbPath, pTop, pFormat, pText, pError, Default(TCommunityResult), 0);
end;

function RunHealthReport(const pDbPath: string; pTop: Integer; const pFormat: string; out pText: string;
  out pError: string; const pCommunities: TCommunityResult; pCycleGroups: Integer): Integer;
var
  Fmt: string;
  Report: THealthReport;
begin
  pText:= '';
  pError:= '';
  Fmt:= if pFormat = '' then 'text' else LowerCase(pFormat);
  if pDbPath = '' then pError:= 'ERROR: report requires --db'
  else if not TFile.Exists(pDbPath) then pError:= 'ERROR: database not found: ' + pDbPath
  else if (Fmt <> 'text') and (Fmt <> 'json') and (Fmt <> 'dot') then
    pError:= 'ERROR: report supports --format text|json|dot (got "' + pFormat + '")';
  if pError <> '' then Exit(2);
  Report:= AnalyzeHealth(LoadHealthInput(pDbPath));
  try
    Report.Communities:= pCommunities;
    Report.DbPath:= pDbPath;
    Report.CycleGroups:= pCycleGroups;
    if Fmt = 'json' then pText:= HealthToJson(Report, pTop)
    else if Fmt = 'dot' then pText:= HealthToDot(Report)
    else pText:= HealthToText(Report, pTop);
  finally
    Report.Free;
  end;
  Result:= 0;
end;

end.
