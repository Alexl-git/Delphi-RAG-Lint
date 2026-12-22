unit DRagLint.Index.LspStats;

{ 2.2 LSPSTATS (owner decision 2026-12-21): the deterministic DL-versus-DelphiLSP disagreement report.

  Input: the index (refs, call_edges, symbols) and the typefacts sidecar beside it. No model call, no DelphiLSP start:
  the facts were asked earlier by `typefacts`. For every fact still valid (site file and declaration file unchanged):
    - GAP      the DL index bound nothing at the site (no refs.symbol_id, no DL call edge) but DelphiLSP answered;
    - AGREE    DL bound the site to the declaration DelphiLSP names;
    - CONFLICT DL bound the site, to a declaration other than the one DelphiLSP names;
    - NO-SITE  no call / member-access ref at the fact's position (the index no longer has that site).
  Gaps are grouped by a lexical site kind (ClassifyLspSite) with counts and the first examples. The counts of one run
  are kept per project and DL version in the table lsp_stats_trend of the index DB (written by the report run, never
  by the indexer; created on first use, so an index that never ran the report keeps today's schema). lsp edges
  (call_edges.resolved_by = 'lsp') are NOT DL answers and are ignored on the DL side. }

interface

uses
    System.SysUtils
  , FireDAC.Comp.Client
  ;

type
  /// <summary>Lexical class of a site DL left unbound.</summary>
  TLspSiteKind = (lskCast, lskGeneric, lskWith, lskInlineVar, lskChain, lskIntrinsic, lskOther);

  /// <summary>One site with the DelphiLSP answer that was stored for it.</summary>
  TLspSiteRow = record
    /// <summary>Site file.</summary>
    Path    : string;
    /// <summary>1-based line.</summary>
    Line    : Integer;
    /// <summary>1-based column.</summary>
    Col     : Integer;
    /// <summary>The site's name.</summary>
    Name    : string;
    /// <summary>DelphiLSP's answer: its declaration text, or owner.member.</summary>
    LspText : string;
    /// <summary>File DelphiLSP names as the declaration.</summary>
    LspPath : string;
    /// <summary>Line DelphiLSP names as the declaration.</summary>
    LspLine : Integer;
    /// <summary>What DL bound (conflicts only): "qualified.name (path:line)", one per target.</summary>
    DlTargets: TArray<string>;
  end;

  /// <summary>Count and first examples of one gap kind.</summary>
  TLspKindStat = record
    /// <summary>Sites of this kind.</summary>
    Count   : Integer;
    /// <summary>The first examples in file, line, column order.</summary>
    Examples: TArray<TLspSiteRow>;
  end;

  /// <summary>Result of one report run.</summary>
  TLspStatsReport = record
    /// <summary>Facts that name a declaration (answered, with a declaration path and line).</summary>
    Facts    : Integer;
    /// <summary>Facts whose site file and declaration file still hash as when they were asked.</summary>
    Used     : Integer;
    /// <summary>Facts whose site or declaration file changed or is gone: ignored.</summary>
    Stale    : Integer;
    /// <summary>Used facts with no call / member-access ref at their position.</summary>
    NoSite   : Integer;
    /// <summary>Sites where DL and DelphiLSP name the same declaration.</summary>
    Agree    : Integer;
    /// <summary>Sites DL left unbound that DelphiLSP resolved.</summary>
    Gaps     : Integer;
    /// <summary>Sites DL bound to another declaration than DelphiLSP's.</summary>
    Conflicts: Integer;
    /// <summary>Gaps by site kind.</summary>
    Kinds    : array[TLspSiteKind] of TLspKindStat;
    /// <summary>The first conflicts (at most the limit given to BuildLspStats).</summary>
    ConflictList: TArray<TLspSiteRow>;
  end;

  /// <summary>One stored run of the trend table.</summary>
  TLspTrendRow = record
    /// <summary>DL version the run was labelled with.</summary>
    DlVersion: string;
    /// <summary>ISO time of the run.</summary>
    RunAt    : string;
    /// <summary>Facts, used facts, agree, gaps and conflicts of that run.</summary>
    Facts, Used, Agree, Gaps, Conflicts: Integer;
    /// <summary>Gaps by kind, in TLspSiteKind order.</summary>
    Kinds    : array[TLspSiteKind] of Integer;
  end;

const
  /// <summary>Kind names as printed in text and JSON.</summary>
  LSP_KIND_NAMES: array[TLspSiteKind] of string = ('cast', 'generic', 'with', 'inline-var', 'chain', 'intrinsic', 'other');

/// <summary>Classifies the site at (pLine, pCol) of a source file by its text only.</summary>
/// <param name="pLines">The file's lines.</param>
/// <param name="pLine">1-based line of the site.</param>
/// <param name="pCol">1-based column of the site's name.</param>
/// <param name="pName">The site's name.</param>
/// <returns>generic (name or receiver carries type arguments), cast (receiver is T(x) or (x as T)), with (no receiver,
/// inside a with block), inline-var (receiver declared by an inline var / for var), intrinsic (compiler routine, no
/// receiver), chain (receiver is a call result or a dotted path), else other. Checked in that order.</returns>
/// <remarks>Deterministic and heuristic: a lexical class for grouping, not a type judgement.</remarks>
function ClassifyLspSite(const pLines: TArray<string>; pLine, pCol: Integer; const pName: string): TLspSiteKind;  // dl:ok unused-public-symbol@2b61 -- REVIEWED 2026-12-21 LZ23-5: public so the DLTester white-box test DLT.V220lspstats.Report can call it; the index covers drag-lint.dproj only, not the test project

/// <summary>Compares the stored DelphiLSP facts with the DL index.</summary>
/// <param name="pConn">The index connection (read only here).</param>
/// <param name="pFactsPath">The typefacts sidecar of the index.</param>
/// <param name="pExamples">Examples kept per gap kind (default 3 when 0).</param>
/// <param name="pConflictLimit">Conflicts listed (all are counted); 0 = 50.</param>
/// <param name="pLibraryDbs">Library indexes (as --library-db): a site DL bound to a library NAME (refs.external_target) agrees when a library declares that name where DelphiLSP says; nil = none.</param>
/// <param name="pReport">The result; zero when there is no sidecar.</param>
/// <returns>False when the sidecar does not exist (nothing compared).</returns>
/// <exception cref="ETypeFactsStore">The sidecar has another schema version.</exception>
function BuildLspStats(const pConn: TFDCustomConnection; const pFactsPath: string; pExamples, pConflictLimit: Integer;
  const pLibraryDbs: TArray<string>; out pReport: TLspStatsReport): Boolean;

/// <summary>The report as text: one counts line, then gaps by kind and the conflicts; nothing more when there is no
/// disagreement.</summary>
/// <param name="pReport">The report.</param>
/// <returns>The text, lines separated by CRLF.</returns>
function LspStatsText(const pReport: TLspStatsReport): string;

/// <summary>The report as one JSON object (counts, gap_kinds with examples, conflicts).</summary>
/// <param name="pReport">The report.</param>
/// <param name="pProject">Project label (the DB base name).</param>
/// <param name="pDlVersion">DL version label of the run.</param>
/// <param name="pRecorded">True when the run was stored in lsp_stats_trend.</param>
/// <returns>The JSON text.</returns>
function LspStatsJson(const pReport: TLspStatsReport; const pProject, pDlVersion: string; pRecorded: Boolean): string;

/// <summary>Stores the counts of a run in lsp_stats_trend (created on first use); replaces the row of the same
/// project and DL version.</summary>
/// <param name="pConn">A writable index connection.</param>
/// <param name="pProject">Project label.</param>
/// <param name="pDlVersion">DL version label.</param>
/// <param name="pReport">The report whose counts are stored.</param>
procedure RecordLspStats(const pConn: TFDCustomConnection; const pProject, pDlVersion: string; const pReport: TLspStatsReport);

/// <summary>The stored runs of a project, oldest DL version first.</summary>
/// <param name="pConn">The index connection.</param>
/// <param name="pProject">Project label.</param>
/// <returns>The rows; empty when the table does not exist or holds none for the project.</returns>
function ReadLspTrend(const pConn: TFDCustomConnection; const pProject: string): TArray<TLspTrendRow>;

/// <summary>The trend as text, one row per DL version with the change from the row before.</summary>
/// <param name="pProject">Project label.</param>
/// <param name="pRows">ReadLspTrend's rows.</param>
/// <returns>The text.</returns>
function LspTrendText(const pProject: string; const pRows: TArray<TLspTrendRow>): string;

/// <summary>The trend as one JSON object.</summary>
/// <param name="pProject">Project label.</param>
/// <param name="pRows">ReadLspTrend's rows.</param>
/// <returns>The JSON text; each row carries delta_gaps and delta_conflicts against the row before (0 for the first).</returns>
function LspTrendJson(const pProject: string; const pRows: TArray<TLspTrendRow>): string;

implementation

uses
    System.IOUtils
  , System.Math
  , System.JSON
  , Data.DB
  , DRagLint.Core.Model // dl:unit DRagLint.Core.Model accepted -- EXTERNAL_KIND_INTRINSIC / EXTERNAL_KIND_NAMESPACE, the kinds the resolver stores
  , System.RegularExpressions
  , System.Generics.Collections
  , System.Generics.Defaults
  , FireDAC.Stan.Param
  , DRagLint.LSP.TypeFacts
  , DRagLint.LSP.TypeFactsStore
  ;

const
  DEFAULT_EXAMPLES = 3;
  DEFAULT_CONFLICTS = 50;
  WITH_LOOKBACK = 25;
  INLINE_LOOKBACK = 200;
  SQL_DL_TARGETS =
    'SELECT s.qualified_name, f.path, s.start_line, s.impl_start_line, s.impl_end_line FROM refs r ' +
    'JOIN symbols s ON s.id = r.symbol_id JOIN files f ON f.id = s.file_id ' +
    'WHERE r.file_id = :p AND r.start_line = :l AND r.start_col = :c AND r.kind IN (''call'', ''member-access'') ' +
    'UNION SELECT s.qualified_name, f.path, s.start_line, s.impl_start_line, s.impl_end_line FROM refs r ' +
    'JOIN call_edges e ON e.ref_id = r.id JOIN symbols s ON s.id = e.target_symbol_id JOIN files f ON f.id = s.file_id ' +
    'WHERE r.file_id = :p AND r.start_line = :l AND r.start_col = :c AND r.kind IN (''call'', ''member-access'')%s';
  SQL_SITE_EXTERNAL =
    'SELECT r.external_kind, r.external_target FROM refs r WHERE r.file_id = :p AND r.start_line = :l AND r.start_col = :c ' +
    'AND r.kind IN (''call'', ''member-access'') AND r.symbol_id IS NULL AND r.external_target IS NOT NULL AND r.external_target <> ''''';
  SQL_LIBRARY_DECL =
    'SELECT f.path, s.start_line, s.impl_start_line, s.impl_end_line FROM symbols s JOIN files f ON f.id = s.file_id ' +
    'WHERE s.qualified_name = :q COLLATE NOCASE';
  SQL_SITE_EXISTS =
    'SELECT COUNT(*) FROM refs r WHERE r.file_id = :p ' +
    'AND r.start_line = :l AND r.start_col = :c AND r.kind IN (''call'', ''member-access'')';
  DDL_TREND =
    'CREATE TABLE IF NOT EXISTS lsp_stats_trend (project TEXT NOT NULL, dl_version TEXT NOT NULL, run_at TEXT NOT NULL, ' +
    'facts INTEGER, used INTEGER, stale INTEGER, agree INTEGER, gaps INTEGER, conflicts INTEGER, gap_cast INTEGER, ' +
    'gap_generic INTEGER, gap_with INTEGER, gap_inline_var INTEGER, gap_chain INTEGER, gap_intrinsic INTEGER, ' +
    'gap_other INTEGER, PRIMARY KEY (project, dl_version))';
  INTRINSICS = ',abs,assert,assigned,chr,clear,concat,copy,dec,default,delete,exclude,exit,finalize,high,include,inc,' +
    'initialize,insert,length,low,new,dispose,odd,ord,pred,read,readln,round,setlength,setstring,sizeof,sqr,str,succ,' +
    'trunc,typeinfo,uniquestring,val,write,writeln,';

{ ---- site classification --------------------------------------------------------------------- }

function IsIntrinsic(const pName: string): Boolean;
begin
  Result:= INTRINSICS.Contains(',' + LowerCase(pName) + ',');
end;

function InsideWith(const pLines: TArray<string>; pLine: Integer; const pPre: string): Boolean;
begin
  if TRegEx.IsMatch(pPre, '\bwith\b[^;]*\bdo\b\s*$', [roIgnoreCase]) then Exit(True);
  var Header: TRegEx:= TRegEx.Create('^\s*(procedure|function|constructor|destructor)\b', [roIgnoreCase]);
  var WithLine: TRegEx:= TRegEx.Create('^\s*with\b', [roIgnoreCase]);
  var Closed: TRegEx:= TRegEx.Create('\bdo\b[^;]*\S[^;]*;\s*$', [roIgnoreCase]);
  Result:= False;
  for var K: Integer:= pLine - 1 downto Max(1, pLine - WITH_LOOKBACK) do
  begin
    var T: string:= pLines[K - 1];
    if Header.IsMatch(T) then Break;
    if WithLine.IsMatch(T) and not Closed.IsMatch(T) then Exit(True);
  end;
end;

function InlineVarReceiver(const pLines: TArray<string>; pLine: Integer; const pRecv: string): Boolean;
begin
  var Decl: TRegEx:= TRegEx.Create('\bvar\s+' + TRegEx.Escape(pRecv) + '\s*(:=|:|\bin\b)', [roIgnoreCase]);
  var Header: TRegEx:= TRegEx.Create('^\s*(procedure|function|constructor|destructor)\b', [roIgnoreCase]);
  Result:= False;
  for var K: Integer:= pLine downto Max(1, pLine - INLINE_LOOKBACK) do
  begin
    var T: string:= pLines[K - 1];
    if Decl.IsMatch(T) then Exit(True);
    if (K < pLine) and Header.IsMatch(T) then Break;
  end;
end;

{ Order: generic, cast, then (no receiver) intrinsic, with, inline-var RHS, then (receiver) inline-var, chain, else other. }
function ClassifyLspSite(const pLines: TArray<string>; pLine, pCol: Integer; const pName: string): TLspSiteKind;  // dl:ok too-many-exit-points@80a3 -- REVIEWED 2026-12-21 LSPSTATS: an ordered classifier; each Exit is one kind of the documented order
begin
  Result:= lskOther;
  if (pLine < 1) or (pLine > Length(pLines)) then Exit;
  var Text: string:= pLines[pLine - 1];
  var Pre: string:= Copy(Text, 1, Max(0, pCol - 1));
  var Post: string:= Copy(Text, Max(1, pCol), MaxInt);
  var HasRecv: Boolean:= TRegEx.IsMatch(Pre, '\.\s*$');
  if TRegEx.IsMatch(Post, '^\w+<[\w.,<>\s]*>') or TRegEx.IsMatch(Pre, '>\s*\.\s*$') then Exit(lskGeneric);
  if TRegEx.IsMatch(Pre, '(\bas\s+[\w.]+\s*\)|\b[TIE][A-Z]\w*\s*\([^()]*\))\s*\.\s*$') then Exit(lskCast);
  if not HasRecv then
  begin
    if IsIntrinsic(pName) then Exit(lskIntrinsic);
    if InsideWith(pLines, pLine, Pre) then Exit(lskWith);
    if TRegEx.IsMatch(Pre, '\bvar\s+\w+\s*(:[^=]*)?:=\s*[^;]*$', [roIgnoreCase]) then Exit(lskInlineVar);
    Exit;
  end;
  var M: TMatch:= TRegEx.Match(Pre, '(\w+)\s*\.\s*$');
  if M.Success and InlineVarReceiver(pLines, pLine, M.Groups[1].Value)
    and not TRegEx.IsMatch(Pre, '\w+\s*\.\s*\w+\s*\.\s*$') then Exit(lskInlineVar);
  if TRegEx.IsMatch(Pre, '[\)\]]\s*\.\s*$') or TRegEx.IsMatch(Pre, '\w+\s*\.\s*\w+\s*\.\s*$') then Exit(lskChain);
end;

{ ---- the comparison ---------------------------------------------------------------------------- }

function ReadLines(const pPath: string; pCache: TDictionary<string, TArray<string>>): TArray<string>;
begin
  if pCache.TryGetValue(LowerCase(pPath), Result) then Exit;
  Result:= nil;
  if FileExists(pPath) then
    try
      Result:= TFile.ReadAllLines(pPath, TEncoding.ANSI);
    except
      on E: EInOutError do Result:= nil;
    end;
  pCache.Add(LowerCase(pPath), Result);
end;

function LspText(const pFact: TTypeFact): string;
begin
  if (pFact.OwnerQName <> '') and (pFact.MemberName <> '') then Result:= pFact.OwnerQName + '.' + pFact.MemberName
  else if pFact.Signature <> '' then Result:= pFact.Signature
  else Result:= pFact.Name;
end;

function ResolvedByColumn(const pConn: TFDCustomConnection): Boolean;
begin
  Result:= pConn.ExecSQLScalar('SELECT COUNT(*) FROM pragma_table_info(''call_edges'') WHERE name = ''resolved_by''') > 0;
end;

{ The files.id of a path (0 when the index has no such file); looked up once per path. }
function FileIdOf(pCache: TDictionary<string, Int64>; pQuery: TFDQuery; const pPath: string): Int64;
begin
  if pCache.TryGetValue(LowerCase(pPath), Result) then Exit;
  pQuery.ParamByName('p').AsString:= pPath;
  pQuery.Open;
  try
    Result:= if pQuery.Eof then 0 else pQuery.Fields[0].AsLargeInt;
  finally
    pQuery.Close;
  end;
  pCache.Add(LowerCase(pPath), Result);
end;

{ True when a declaration at pPath:pLine (implementation span pImplStart..pImplEnd, NULL = none) is the routine DelphiLSP names:
  the same file and either the declaration line or the implementation span holds DelphiLSP's line. }
function SameRoutine(const pFact: TTypeFact; const pPath: string; pLine: Integer; const pImplStart, pImplEnd: TField): Boolean;
begin
  Result:= SameText(pPath, pFact.DeclPath) and ((pLine = pFact.DeclLine)
    or (not pImplStart.IsNull and (pFact.DeclLine >= pImplStart.AsInteger) and (pFact.DeclLine <= Max(pImplStart.AsInteger, pImplEnd.AsInteger))));
end;

{ refs.external_kind is a lazy column: an index written before it existed has none (and no external_target worth reading). }
function ExternalKindColumn(const pConn: TFDCustomConnection): Boolean;
begin
  Result:= pConn.ExecSQLScalar('SELECT COUNT(*) FROM pragma_table_info(''refs'') WHERE name = ''external_kind''') > 0;
end;

{ Opens one library index. ReadWrite like the report's own index connection: a ReadOnly SQLite connection to a WAL database
  without its -shm answers "disk I/O error"; nothing is written to it. }
function OpenLibrary(const pPath: string): TFDConnection;
begin
  Result:= TFDConnection.Create(nil);
  try
    Result.Params.Values['DriverID']:= 'SQLite';
    Result.Params.Values['Database']:= pPath;
    Result.Params.Values['OpenMode']:= 'ReadWrite';
    Result.Params.Values['LockingMode']:= 'Normal';
    Result.Params.Values['StringFormat']:= 'Unicode';
    Result.Connected:= True;
  except
    Result.Free;
    raise;
  end;
end;

{ True when a library index declares the qualified name pQName at the routine DelphiLSP names. }
function LibraryDeclares(const pLibs: TArray<TFDConnection>; pQuery: TFDQuery; const pQName: string; const pFact: TTypeFact): Boolean;
begin
  Result:= False;
  var QParam: TFDParam:= pQuery.ParamByName('q');
  for var Lib: TFDConnection in pLibs do
  begin
    pQuery.Connection:= Lib;
    QParam.AsString:= pQName;
    pQuery.Open;
    try
      while not pQuery.Eof do
      begin
        if SameRoutine(pFact, pQuery.Fields[0].AsString, pQuery.Fields[1].AsInteger, pQuery.Fields[2], pQuery.Fields[3]) then Exit(True);
        pQuery.Next;
      end;
    finally
      pQuery.Close;
    end;
  end;
end;

{ A gap site DL stored as library-bound: a compiler intrinsic or a namespace segment (no routine anywhere; DelphiLSP's
  answer is that built-in or unit), or a library routine name a --library-db declares where DelphiLSP says. }
function ExternalAgrees(pQuery, pLibQuery: TFDQuery; const pLibs: TArray<TFDConnection>; pFileId: Int64; const pFact: TTypeFact): Boolean;
begin
  Result:= False;
  pQuery.ParamByName('p').AsLargeInt:= pFileId;
  pQuery.ParamByName('l').AsInteger:= pFact.Line;
  pQuery.ParamByName('c').AsInteger:= pFact.Col;
  pQuery.Open;
  try
    while not pQuery.Eof do
    begin
      var Kind: string:= pQuery.Fields[0].AsString;
      if (Kind = EXTERNAL_KIND_INTRINSIC) or (Kind = EXTERNAL_KIND_NAMESPACE) then Exit(True);
      if (Kind = '') and (Length(pLibs) > 0) and LibraryDeclares(pLibs, pLibQuery, pQuery.Fields[1].AsString, pFact) then Exit(True);
      pQuery.Next;
    end;
  finally
    pQuery.Close;
  end;
end;

function BuildLspStats(const pConn: TFDCustomConnection; const pFactsPath: string; pExamples, pConflictLimit: Integer;
  const pLibraryDbs: TArray<string>; out pReport: TLspStatsReport): Boolean;
var
  Facts : TArray<TTypeFact>;
  Hashes: TDictionary<string, string>;
  Lines : TDictionary<string, TArray<string>>;
  Dl    : TFDQuery;
  Exists: TFDQuery;
  FileIdQ: TFDQuery;
  FileIds: TDictionary<string, Int64>;
  ExtQ  : TFDQuery;
  LibQ  : TFDQuery;
  Libs  : TArray<TFDConnection>;
begin
  pReport:= Default(TLspStatsReport);
  if not FileExists(pFactsPath) then Exit(False);
  Result:= True;
  if pExamples <= 0 then pExamples:= DEFAULT_EXAMPLES;
  if pConflictLimit <= 0 then pConflictLimit:= DEFAULT_CONFLICTS;
  var Store: TTypeFactsStore:= TTypeFactsStore.Create(pFactsPath);
  try
    Facts:= Store.AnsweredWithDecl;
  finally
    Store.Free;
  end;
  Hashes:= TDictionary<string, string>.Create;
  Lines:= TDictionary<string, TArray<string>>.Create;
  Dl:= TFDQuery.Create(nil);
  Exists:= TFDQuery.Create(nil);
  FileIdQ:= TFDQuery.Create(nil);
  FileIds:= TDictionary<string, Int64>.Create;
  ExtQ:= TFDQuery.Create(nil);
  LibQ:= TFDQuery.Create(nil);
  Libs:= nil;
  try
    for var LibPath: string in pLibraryDbs do
      if TFile.Exists(LibPath) and not SameText(LibPath, 'none') then Libs:= Libs + [OpenLibrary(LibPath)];
    ExtQ.Connection:= pConn;
    ExtQ.SQL.Text:= if ExternalKindColumn(pConn) then SQL_SITE_EXTERNAL else '';
    LibQ.SQL.Text:= SQL_LIBRARY_DECL;
    FileIdQ.Connection:= pConn;
    FileIdQ.SQL.Text:= 'SELECT id FROM files WHERE path = :p COLLATE NOCASE LIMIT 1';
    Dl.Connection:= pConn;
    Dl.SQL.Text:= Format(SQL_DL_TARGETS, [if ResolvedByColumn(pConn) then ' AND e.resolved_by IS NULL' else '']);
    Exists.Connection:= pConn;
    Exists.SQL.Text:= SQL_SITE_EXISTS;
    for var F: TTypeFact in Facts do
    begin
      Inc(pReport.Facts);
      var SiteHash, DeclHash: string;
      if not Hashes.TryGetValue(LowerCase(F.FilePath), SiteHash) then
      begin
        SiteHash:= FileContentHash(F.FilePath);
        Hashes.Add(LowerCase(F.FilePath), SiteHash);
      end;
      if not Hashes.TryGetValue(LowerCase(F.DeclPath), DeclHash) then
      begin
        DeclHash:= FileContentHash(F.DeclPath);
        Hashes.Add(LowerCase(F.DeclPath), DeclHash);
      end;
      if (SiteHash = '') or (SiteHash <> F.FileHash) or (DeclHash <> F.DeclHash) then
      begin
        Inc(pReport.Stale);
        Continue;
      end;
      Inc(pReport.Used);
      var FileId: Int64:= FileIdOf(FileIds, FileIdQ, F.FilePath);
      Exists.ParamByName('p').AsLargeInt:= FileId;  // dl:ok field-by-name-in-loop@ef7c -- REVIEWED 2026-12-21 LSPSTATS: three parameters set once per fact, the loop body is dominated by the query
      Exists.ParamByName('l').AsInteger:= F.Line;
      Exists.ParamByName('c').AsInteger:= F.Col;
      Exists.Open;  // dl:ok query-in-loop@2232 -- REVIEWED 2026-12-21 LSPSTATS: one indexed lookup per stored fact, as the lsp-edges stage
      var Sites: Integer:= Exists.Fields[0].AsInteger;
      Exists.Close;
      if Sites = 0 then
      begin
        Inc(pReport.NoSite);
        Continue;
      end;
      var Row: TLspSiteRow;
      Row.Path:= F.FilePath;
      Row.Line:= F.Line;
      Row.Col:= F.Col;
      Row.Name:= F.Name;
      Row.LspText:= LspText(F);
      Row.LspPath:= F.DeclPath;
      Row.LspLine:= F.DeclLine;
      Row.DlTargets:= nil;
      var Same: Boolean:= False;
      Dl.ParamByName('p').AsLargeInt:= FileId;
      Dl.ParamByName('l').AsInteger:= F.Line;
      Dl.ParamByName('c').AsInteger:= F.Col;
      Dl.Open;  // dl:ok query-in-loop@211b -- REVIEWED 2026-12-21 LSPSTATS: one indexed lookup per stored fact (a few thousand); a set query would need the facts in a temp table
      try
        while not Dl.Eof do
        begin
          Row.DlTargets:= Row.DlTargets + [Format('%s (%s:%d)', [Dl.Fields[0].AsString, Dl.Fields[1].AsString, Dl.Fields[2].AsInteger])];
          { DelphiLSP's hover goes to the body: the declaration line OR the routine's implementation span is the same routine }
          if SameRoutine(F, Dl.Fields[1].AsString, Dl.Fields[2].AsInteger, Dl.Fields[3], Dl.Fields[4]) then Same:= True;
          Dl.Next;
        end;
      finally
        Dl.Close;
      end;
      if (Length(Row.DlTargets) = 0) and (ExtQ.SQL.Text <> '') and ExternalAgrees(ExtQ, LibQ, Libs, FileId, F) then Inc(pReport.Agree)
      else if Length(Row.DlTargets) = 0 then
      begin
        Inc(pReport.Gaps);
        var K: TLspSiteKind:= ClassifyLspSite(ReadLines(F.FilePath, Lines), F.Line, F.Col, F.Name);
        Inc(pReport.Kinds[K].Count);
        if Length(pReport.Kinds[K].Examples) < pExamples then pReport.Kinds[K].Examples:= pReport.Kinds[K].Examples + [Row];
      end
      else if Same then Inc(pReport.Agree)
      else
      begin
        Inc(pReport.Conflicts);
        if Length(pReport.ConflictList) < pConflictLimit then pReport.ConflictList:= pReport.ConflictList + [Row];
      end;
    end;
  finally
    for var Lib: TFDConnection in Libs do Lib.Free;
    LibQ.Free;
    ExtQ.Free;
    FileIds.Free;
    FileIdQ.Free;
    Exists.Free;
    Dl.Free;
    Lines.Free;
    Hashes.Free;
  end;
end;

{ ---- rendering --------------------------------------------------------------------------------- }

function CountsLine(const pR: TLspStatsReport): string;
begin
  Result:= Format('lsp-stats: facts=%d used=%d stale=%d no-site=%d agree=%d gaps=%d conflicts=%d',
    [pR.Facts, pR.Used, pR.Stale, pR.NoSite, pR.Agree, pR.Gaps, pR.Conflicts]);
end;

function SiteText(const pRow: TLspSiteRow): string;
begin
  Result:= Format('%s:%d:%d  %s  -> %s (%s:%d)', [pRow.Path, pRow.Line, pRow.Col, pRow.Name, pRow.LspText, pRow.LspPath, pRow.LspLine]);
end;

function LspStatsText(const pReport: TLspStatsReport): string;
begin
  var B: TStringBuilder:= TStringBuilder.Create;
  try
    B.AppendLine(CountsLine(pReport) + if (pReport.Gaps = 0) and (pReport.Conflicts = 0) then ' -- no disagreements' else '');
    if pReport.Gaps > 0 then
    begin
      B.AppendLine('gaps by kind (DL bound nothing, DelphiLSP resolved):');
      for var K: TLspSiteKind:= Low(TLspSiteKind) to High(TLspSiteKind) do
        if pReport.Kinds[K].Count > 0 then
        begin
          B.AppendLine(Format('  %-11s %d', [LSP_KIND_NAMES[K], pReport.Kinds[K].Count]));
          for var E: TLspSiteRow in pReport.Kinds[K].Examples do B.AppendLine('    ' + SiteText(E));
        end;
    end;
    if pReport.Conflicts > 0 then
    begin
      B.AppendLine(Format('conflicts (DL and DelphiLSP name different targets): %d, showing %d', [pReport.Conflicts, Length(pReport.ConflictList)]));
      for var C: TLspSiteRow in pReport.ConflictList do
      begin
        B.AppendLine(Format('  %s:%d:%d  %s', [C.Path, C.Line, C.Col, C.Name]));
        B.AppendLine('    DL : ' + string.Join('; ', C.DlTargets));
        B.AppendLine(Format('    LSP: %s (%s:%d)', [C.LspText, C.LspPath, C.LspLine]));
      end;
    end;
    Result:= B.ToString;
  finally
    B.Free;
  end;
end;
function RowJson(const pRow: TLspSiteRow): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('file', pRow.Path);
  Result.AddPair('line', TJSONNumber.Create(pRow.Line));
  Result.AddPair('col', TJSONNumber.Create(pRow.Col));
  Result.AddPair('name', pRow.Name);
  var L: TJSONObject:= TJSONObject.Create;
  L.AddPair('target', pRow.LspText);
  L.AddPair('file', pRow.LspPath);
  L.AddPair('line', TJSONNumber.Create(pRow.LspLine));
  Result.AddPair('lsp', L);
  if Length(pRow.DlTargets) > 0 then
  begin
    var A: TJSONArray:= TJSONArray.Create;
    for var T: string in pRow.DlTargets do A.Add(T);
    Result.AddPair('dl', A);
  end;
end;

function LspStatsJson(const pReport: TLspStatsReport; const pProject, pDlVersion: string; pRecorded: Boolean): string;
begin
  var O: TJSONObject:= TJSONObject.Create;
  try
    O.AddPair('project', pProject);
    O.AddPair('dl_version', pDlVersion);
    O.AddPair('facts', TJSONNumber.Create(pReport.Facts));
    O.AddPair('used', TJSONNumber.Create(pReport.Used));
    O.AddPair('stale', TJSONNumber.Create(pReport.Stale));
    O.AddPair('no_site', TJSONNumber.Create(pReport.NoSite));
    O.AddPair('agree', TJSONNumber.Create(pReport.Agree));
    O.AddPair('gaps', TJSONNumber.Create(pReport.Gaps));
    O.AddPair('conflicts', TJSONNumber.Create(pReport.Conflicts));
    O.AddPair('recorded', TJSONBool.Create(pRecorded));
    var Kinds: TJSONArray:= TJSONArray.Create;
    for var K: TLspSiteKind:= Low(TLspSiteKind) to High(TLspSiteKind) do
    begin
      var KO: TJSONObject:= TJSONObject.Create;
      KO.AddPair('kind', LSP_KIND_NAMES[K]);
      KO.AddPair('count', TJSONNumber.Create(pReport.Kinds[K].Count));
      var Ex: TJSONArray:= TJSONArray.Create;
      for var E: TLspSiteRow in pReport.Kinds[K].Examples do Ex.Add(RowJson(E));
      KO.AddPair('examples', Ex);
      Kinds.Add(KO);
    end;
    O.AddPair('gap_kinds', Kinds);
    var Cs: TJSONArray:= TJSONArray.Create;
    for var C: TLspSiteRow in pReport.ConflictList do Cs.Add(RowJson(C));
    O.AddPair('conflict_list', Cs);
    Result:= O.ToJSON;
  finally
    O.Free;
  end;
end;

{ ---- the trend table --------------------------------------------------------------------------- }

procedure RecordLspStats(const pConn: TFDCustomConnection; const pProject, pDlVersion: string; const pReport: TLspStatsReport);
begin
  pConn.ExecSQL(DDL_TREND);
  pConn.ExecSQL('INSERT OR REPLACE INTO lsp_stats_trend (project, dl_version, run_at, facts, used, stale, agree, gaps, conflicts, ' +
    'gap_cast, gap_generic, gap_with, gap_inline_var, gap_chain, gap_intrinsic, gap_other) VALUES ' +
    '(:p, :v, :t, :f, :u, :s, :a, :g, :c, :k0, :k1, :k2, :k3, :k4, :k5, :k6)',
    [pProject, pDlVersion, FormatDateTime('yyyy-mm-dd"T"hh:nn:ss', Now), pReport.Facts, pReport.Used, pReport.Stale, pReport.Agree,
     pReport.Gaps, pReport.Conflicts, pReport.Kinds[lskCast].Count, pReport.Kinds[lskGeneric].Count, pReport.Kinds[lskWith].Count,
     pReport.Kinds[lskInlineVar].Count, pReport.Kinds[lskChain].Count, pReport.Kinds[lskIntrinsic].Count, pReport.Kinds[lskOther].Count]);
end;

{ -1 / 0 / 1: dotted numeric segments compare as numbers, anything else as text. }
function CompareVersion(const pA, pB: string): Integer;
begin
  var SA: TArray<string>:= pA.Split(['.', '-']);
  var SB: TArray<string>:= pB.Split(['.', '-']);
  for var I: Integer:= 0 to Max(Length(SA), Length(SB)) - 1 do
  begin
    var A: string:= if I < Length(SA) then SA[I] else '';
    var B: string:= if I < Length(SB) then SB[I] else '';
    var NA, NB: Integer;
    if TryStrToInt(A, NA) and TryStrToInt(B, NB) then
    begin
      if NA <> NB then Exit(if NA < NB then -1 else 1);
    end
    else if A <> B then Exit(if CompareText(A, B) < 0 then -1 else 1);
  end;
  Result:= 0;
end;

function ReadLspTrend(const pConn: TFDCustomConnection; const pProject: string): TArray<TLspTrendRow>;
var
  Q: TFDQuery;
begin
  Result:= nil;
  if pConn.ExecSQLScalar('SELECT COUNT(*) FROM sqlite_master WHERE type = ''table'' AND name = ''lsp_stats_trend''') = 0 then Exit;
  Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= pConn;
    Q.SQL.Text:= 'SELECT dl_version, run_at, facts, used, agree, gaps, conflicts, gap_cast, gap_generic, gap_with, gap_inline_var, ' +
      'gap_chain, gap_intrinsic, gap_other FROM lsp_stats_trend WHERE project = :p';
    Q.ParamByName('p').AsString:= pProject;
    Q.Open;
    while not Q.Eof do
    begin
      var R: TLspTrendRow;
      R.DlVersion:= Q.Fields[0].AsString;
      R.RunAt:= Q.Fields[1].AsString;
      R.Facts:= Q.Fields[2].AsInteger;
      R.Used:= Q.Fields[3].AsInteger;
      R.Agree:= Q.Fields[4].AsInteger;
      R.Gaps:= Q.Fields[5].AsInteger;
      R.Conflicts:= Q.Fields[6].AsInteger;
      for var K: TLspSiteKind:= Low(TLspSiteKind) to High(TLspSiteKind) do R.Kinds[K]:= Q.Fields[7 + Ord(K)].AsInteger;
      Result:= Result + [R];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
  TArray.Sort<TLspTrendRow>(Result, TComparer<TLspTrendRow>.Construct(
    function(const pL, pR: TLspTrendRow): Integer
    begin
      Result:= CompareVersion(pL.DlVersion, pR.DlVersion);
    end));
end;

function Signed(pValue: Integer): string;
begin
  Result:= if pValue > 0 then '+' + IntToStr(pValue) else IntToStr(pValue);
end;

function LspTrendText(const pProject: string; const pRows: TArray<TLspTrendRow>): string;
begin
  if Length(pRows) = 0 then Exit('lsp-stats trend: ' + pProject + ' -- no runs recorded (run lsp-stats first)' + sLineBreak);
  var B: TStringBuilder:= TStringBuilder.Create;
  try
    B.AppendLine('lsp-stats trend: ' + pProject);
    B.AppendLine(Format('  %-12s %-19s %6s %6s %9s  %s', ['dl-version', 'run-at', 'facts', 'gaps', 'conflicts', 'change (gaps, conflicts)']));
    for var I: Integer:= 0 to High(pRows) do
    begin
      var R: TLspTrendRow:= pRows[I];
      var Chg: string:= if I = 0 then '-' else Signed(R.Gaps - pRows[I - 1].Gaps) + ', ' + Signed(R.Conflicts - pRows[I - 1].Conflicts);
      B.AppendLine(Format('  %-12s %-19s %6d %6d %9d  %s', [R.DlVersion, R.RunAt, R.Facts, R.Gaps, R.Conflicts, Chg]));
    end;
    Result:= B.ToString;
  finally
    B.Free;
  end;
end;
function LspTrendJson(const pProject: string; const pRows: TArray<TLspTrendRow>): string;
begin
  var O: TJSONObject:= TJSONObject.Create;
  try
    O.AddPair('project', pProject);
    var A: TJSONArray:= TJSONArray.Create;
    for var I: Integer:= 0 to High(pRows) do
    begin
      var R: TLspTrendRow:= pRows[I];
      var RO: TJSONObject:= TJSONObject.Create;
      RO.AddPair('dl_version', R.DlVersion);
      RO.AddPair('run_at', R.RunAt);
      RO.AddPair('facts', TJSONNumber.Create(R.Facts));
      RO.AddPair('used', TJSONNumber.Create(R.Used));
      RO.AddPair('agree', TJSONNumber.Create(R.Agree));
      RO.AddPair('gaps', TJSONNumber.Create(R.Gaps));
      RO.AddPair('conflicts', TJSONNumber.Create(R.Conflicts));
      RO.AddPair('delta_gaps', TJSONNumber.Create(if I = 0 then 0 else R.Gaps - pRows[I - 1].Gaps));
      RO.AddPair('delta_conflicts', TJSONNumber.Create(if I = 0 then 0 else R.Conflicts - pRows[I - 1].Conflicts));
      var KO: TJSONObject:= TJSONObject.Create;
      for var K: TLspSiteKind:= Low(TLspSiteKind) to High(TLspSiteKind) do KO.AddPair(LSP_KIND_NAMES[K], TJSONNumber.Create(R.Kinds[K]));
      RO.AddPair('gap_kinds', KO);
      A.Add(RO);
    end;
    O.AddPair('runs', A);
    Result:= O.ToJSON;
  finally
    O.Free;
  end;
end;

end.
