unit DRagLint.CLI.EdgeMode;

{ 2.2 LSPLINT (owner decision 2026-12-21): DL + LSP call edges are the standard for queries, lint, lint-all and charts
  whenever DelphiLSP facts exist, with four guards:
    1. every lint / lint-all / chart run says which edges it read: 'edges: dl N, lsp M, facts coverage X %'
       (stderr for text, a note row / field for JSON);
    2. a finding that exists only because of an lsp edge carries [lsp] (text) / "via": "lsp" (JSON);
    3. baselines and bundles record the edge mode; a comparison across modes is REFUSED (see EdgeModeMismatch);
    4. --dl-only reads DL edges alone everywhere (DRagLint.Storage.FileMembership.InstallDlOnlyEdgeShadow).

  Guard 2 is measured, not guessed: when the index holds lsp edges, the verb first runs once with DL edges alone
  (collecting only the finding keys, printing nothing), then for real; a finding whose key the DL pass lacks is the
  lsp edges' own. An index without lsp edges runs once, exactly as before. }

interface

uses
    System.SysUtils
  , System.JSON
  , DRagLint.Core.Model  // dl:unit DRagLint.Core.Model accepted -- TLintFinding is the record the attribution tags
  , DRagLint.CLI.Common
  ;

const
  /// <summary>Edge mode of a run that read DL edges only (no lsp edge in the index, or --dl-only).</summary>
  EDGE_MODE_DL = 'dl';
  /// <summary>Edge mode of a run that read DL edges and at least one lsp edge.</summary>
  EDGE_MODE_MIXED = 'dl+lsp';
  /// <summary>The rule id of the JSON note row that carries the census (not a finding: no exit code, no baseline).</summary>
  EDGES_ROW = 'lint-edges';

type
  /// <summary>Which call edges a run read: the census behind guard 1 and the mode behind guard 3.</summary>
  TEdgeCensus = record
    /// <summary>DL call edges in the index (resolved_by NULL).</summary>
    Dl: Int64;
    /// <summary>lsp call edges in the index, used or not.</summary>
    Lsp: Int64;
    /// <summary>The run hid the lsp edges (--dl-only).</summary>
    DlOnly: Boolean;
    /// <summary>Rows in the typefacts sidecar beside the index (0 without one).</summary>
    FactsTotal: Integer;
    /// <summary>Sidecar rows DelphiLSP answered (timeouts, errors, nulls and unasked sites are not).</summary>
    FactsAnswered: Integer;
    /// <summary>The lsp edges the run read: Lsp, or 0 under --dl-only.</summary>
    /// <returns>The count.</returns>
    function LspUsed: Int64;
    /// <summary>True when the typed rules could read DelphiLSP type facts: the sidecar has answered rows and the run is
    /// not --dl-only (2.4: --dl-only keeps the facts from the rules, as it keeps the lsp edges).</summary>
    /// <returns>The state.</returns>
    function FactsRead: Boolean;
    /// <summary>EDGE_MODE_MIXED when the run read an lsp edge or type facts (FactsRead), else EDGE_MODE_DL.</summary>
    /// <returns>The mode.</returns>
    /// <remarks>Since 2.4 the facts count: a baseline a 2.2 / 2.3 run wrote on an index with facts but no lsp edge says
    /// dl and is refused once by a default run (the refusal names the way out).</remarks>
    function Mode: string;
    /// <summary>FactsAnswered as a whole percentage of FactsTotal, rounded down; 0 without facts.</summary>
    /// <returns>0..100.</returns>
    function CoveragePct: Integer;
    /// <summary>The banner: 'edges: dl N, lsp M, facts coverage X %', plus the unused lsp edges under --dl-only, plus
    /// ' (--dl-only: typed rules read no type facts, F answered fact(s) not used)' under --dl-only with answered facts.</summary>
    /// <returns>One line.</returns>
    function Line: string;
    /// <summary>The census as a JSON object: mode, dl, lsp, lsp_not_used and facts_not_used (the answered facts
    /// the typed rules did not read; both only under --dl-only), facts_coverage.</summary>
    /// <returns>A new object, owned by the caller.</returns>
    function Json: TJSONObject;
    /// <summary>True when lsp edges or DelphiLSP facts are in play: the index holds an lsp edge, a typefacts sidecar
    /// has rows, or the run is --dl-only. Only then does a --json document carry the NoteRow.</summary>
    /// <returns>False on an index that never saw facts: its --json document stays exactly what it was before 2.2, so
    /// a consumer that counts rows keeps its count (the text banner on stderr is printed either way).</returns>
    function InPlay: Boolean;
    /// <summary>The --json note row of a lint run: a finding row's shape (rule lint-edges, severity info, no file, no
    /// position), message = Line, reason = Mode, and edges = Json.</summary>
    /// <returns>A new object, owned by the caller.</returns>
    function NoteRow: TJSONObject;
  end;

/// <summary>Counts the call edges of an index and the facts of its typefacts sidecar.</summary>
/// <param name="pDbPath">The project index; '' or a missing file gives an all-zero census.</param>
/// <returns>The census; DlOnly is the run's --dl-only (GDlOnlyEdgeShadow).</returns>
/// <remarks>Reads main.call_edges, so the --dl-only shadow view does not hide the count. Never raises: an index or a
/// sidecar that cannot be read counts as empty.</remarks>
function TakeEdgeCensus(const pDbPath: string): TEdgeCensus;

/// <summary>The refusal text of guard 3, or '' when the two modes may be compared.</summary>
/// <param name="pWhat">What was recorded, e.g. 'baseline x.json' or 'bundle y.zip'.</param>
/// <param name="pRecordedMode">The recorded mode; '' (a file from before 2.2) counts as EDGE_MODE_DL.</param>
/// <param name="pRecordedCoverage">The recorded facts coverage, -1 when not recorded.</param>
/// <param name="pRun">This run's census.</param>
/// <returns>'' for the same mode; else one sentence naming both modes and the way out.</returns>
/// <remarks>Refused rather than compared on the DL subset: a finding's DL twin can differ in message or vanish, and a
/// "fixed" finding that only an lsp edge removed would be reported as a fix. Like with like keeps every count true.</remarks>
function EdgeModeMismatch(const pWhat, pRecordedMode: string; pRecordedCoverage: Integer; const pRun: TEdgeCensus): string;

/// <summary>Runs a lint verb with guard 2: a DL-only collecting pass first when an index of the run holds lsp edges or
/// its typefacts sidecar holds answered facts.</summary>
/// <param name="pArgs">The verb's arguments.</param>
/// <param name="pDbs">The indexes the run reads; the first with an lsp edge or answered facts turns the pass on.</param>
/// <param name="pRun">The verb's body; called once, or twice (collecting, then for real).</param>
/// <returns>pRun's result of the real pass.</returns>
/// <remarks>The collecting pass runs with --quiet and the shadow on, and ends in FinalizeAndOutput
/// (CollectingDlFindings) before any output. Skipped under --dl-only and inside a collecting pass.</remarks>
function RunWithLspAttribution(const pArgs: TArgs; const pDbs: TArray<string>; const pRun: TFunc<TArgs, Integer>): Integer;

/// <summary>Sets the run's --dl-only for every reader opened from now on (GDlOnlyEdgeShadow); for verbs that parse their own arguments.</summary>
/// <param name="pOn">True hides the lsp edges.</param>
procedure SetDlOnlyEdges(pOn: Boolean);

/// <summary>True while the collecting pass of RunWithLspAttribution runs.</summary>
/// <returns>The state.</returns>
function CollectingDlFindings: Boolean;

/// <summary>Records the findings of the collecting pass (FinalizeAndOutput calls it, then returns).</summary>
/// <param name="pFindings">Every finding of the DL-only pass.</param>
procedure CollectDlFindings(const pFindings: TArray<TLintFinding>);

/// <summary>Sets Via = 'lsp' on each finding the DL-only pass did not have; a no-op outside an attributed run.</summary>
/// <param name="pFindings">The findings of the real pass, tagged in place.</param>
/// <returns>The number tagged.</returns>
function MarkLspFindings(var pFindings: TArray<TLintFinding>): Integer;

implementation

uses
    System.Generics.Collections
  , FireDAC.Comp.Client
  , DRagLint.Storage.FileMembership  // dl:unit DRagLint.Storage.FileMembership accepted -- GDlOnlyEdgeShadow is the run's --dl-only, read here and set by the attribution pass
  , DRagLint.LSP.TypeFactsStore
  ;

const
  PCT = 100;

var
  { the attribution state of the current run: one writer, RunWithLspAttribution }
  GCollecting: Boolean = False;  { FinalizeAndOutput (1000 lines deep in every lint verb) must know it is the collecting pass; set and cleared only by RunWithLspAttribution }
  GDlKeys    : TDictionary<string, Boolean> = nil;  { the DL pass's keys, read by the real pass's FinalizeAndOutput; owned and freed by RunWithLspAttribution }

function TEdgeCensus.LspUsed: Int64;
begin
  Result:= if DlOnly then 0 else Lsp;
end;

function TEdgeCensus.FactsRead: Boolean;
begin
  Result:= (not DlOnly) and (FactsAnswered > 0);
end;

function TEdgeCensus.Mode: string;
begin
  Result:= if (LspUsed > 0) or FactsRead then EDGE_MODE_MIXED else EDGE_MODE_DL;
end;

function TEdgeCensus.CoveragePct: Integer;
begin
  Result:= if FactsTotal <= 0 then 0 else (FactsAnswered * PCT) div FactsTotal;
end;

function TEdgeCensus.Line: string;
begin
  Result:= Format('edges: dl %d, lsp %d, facts coverage %d %%', [Dl, LspUsed, CoveragePct]);
  if DlOnly and (Lsp > 0) then Result:= Result + Format(' (--dl-only: %d lsp edge(s) not used)', [Lsp]);
  if DlOnly and (FactsAnswered > 0) then
  begin
    Result:= Result + Format(' (--dl-only: typed rules read no type facts, %d answered fact(s) not used)', [FactsAnswered]);
  end;
end;

function TEdgeCensus.Json: TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('mode', Mode);
  Result.AddPair('dl', TJSONNumber.Create(Dl));
  Result.AddPair('lsp', TJSONNumber.Create(LspUsed));
  if DlOnly then
  begin
    Result.AddPair('lsp_not_used', TJSONNumber.Create(Lsp));
    Result.AddPair('facts_not_used', TJSONNumber.Create(FactsAnswered));
  end;
  Result.AddPair('facts_coverage', TJSONNumber.Create(CoveragePct));
end;

function TEdgeCensus.InPlay: Boolean;
begin
  Result:= (Lsp > 0) or (FactsTotal > 0) or DlOnly;
end;

function TEdgeCensus.NoteRow: TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('rule', EDGES_ROW);
  Result.AddPair('severity', 'info');
  Result.AddPair('file_path', '');
  for var Key: string in TArray<string>.Create('start_line', 'start_col', 'end_line', 'end_col') do
    Result.AddPair(Key, TJSONNumber.Create(0));
  Result.AddPair('message', Line);
  Result.AddPair('reason', Mode);
  Result.AddPair('edges', Json);
end;

{ A reader on pPath; nil when it cannot be opened. }
function OpenReader(const pPath: string): TFDConnection;
begin
  Result:= nil;
  if (pPath = '') or not FileExists(pPath) then Exit;
  Result:= TFDConnection.Create(nil);
  try
    ConnectReadOnly(Result, pPath);
  except
    on E: Exception do FreeAndNil(Result); { an unreadable file counts as absent (the census is advisory) }
  end;
end;

function HasResolvedBy(const pConn: TFDConnection): Boolean;
begin
  Result:= pConn.ExecSQLScalar('SELECT COUNT(*) FROM pragma_table_info(''call_edges'', ''main'') WHERE name = ''resolved_by''') > 0;
end;

procedure CountFacts(const pDbPath: string; var pCensus: TEdgeCensus);
begin
  var Conn: TFDConnection:= OpenReader(TypeFactsPathFor(pDbPath));
  if Conn = nil then Exit;
  try
    try
      var Q: TFDQuery:= TFDQuery.Create(nil);
      try
        Q.Connection:= Conn;
        Q.SQL.Text:= 'SELECT COUNT(*), COALESCE(SUM(CASE WHEN outcome = ''answered'' THEN 1 ELSE 0 END), 0) FROM type_facts';
        Q.Open;
        pCensus.FactsTotal:= Q.Fields[0].AsInteger;
        pCensus.FactsAnswered:= Q.Fields[1].AsInteger;
      finally
        Q.Free;
      end;
    except  // dl:ok try-except-swallowed@b526 -- REVIEWED 2026-12-21 LSPLINT: a sidecar of another schema or a broken file counts as "no facts"; the census is advisory and the lsp-edges stage reports the sidecar itself
      on E: Exception do
      begin
        pCensus.FactsTotal:= 0;
        pCensus.FactsAnswered:= 0;
      end;
    end;
  finally
    Conn.Free;
  end;
end;

function TakeEdgeCensus(const pDbPath: string): TEdgeCensus;
begin
  Result:= Default(TEdgeCensus);
  Result.DlOnly:= GDlOnlyEdgeShadow;
  var Conn: TFDConnection:= OpenReader(pDbPath);
  if Conn = nil then Exit;
  try
    try
      var Total: Int64:= Conn.ExecSQLScalar('SELECT COUNT(*) FROM main.call_edges');
      if HasResolvedBy(Conn) then
        Result.Lsp:= Conn.ExecSQLScalar('SELECT COUNT(*) FROM main.call_edges WHERE resolved_by = ''lsp''');
      Result.Dl:= Total - Result.Lsp;
    except  // dl:ok try-except-swallowed@01e8 -- REVIEWED 2026-12-21 LSPLINT: an index without call_edges (a fresh or foreign file) counts as no edges; the verb that opened it reports the real problem
      on E: Exception do
      begin
        Result.Dl:= 0;
        Result.Lsp:= 0;
      end;
    end;
  finally
    Conn.Free;
  end;
  CountFacts(pDbPath, Result);
end;

{ True when the index holds at least one lsp call edge; False on one that never held any (no resolved_by column). }
function IndexHasLspEdges(const pDbPath: string): Boolean;
begin
  Result:= False;
  var Conn: TFDConnection:= OpenReader(pDbPath);
  if Conn = nil then Exit;
  try
    try
      Result:= HasResolvedBy(Conn) and
        (Conn.ExecSQLScalar('SELECT COUNT(*) FROM (SELECT 1 FROM main.call_edges WHERE resolved_by = ''lsp'' LIMIT 1)') > 0);
    except  { no call_edges table = no lsp edge: the run goes on single-pass and its own open reports the file }
      on E: Exception do Result:= False;
    end;
  finally
    Conn.Free;
  end;
end;

{ 2.4: True when the typefacts sidecar of the index holds an answered fact -- the typed rules read it, so guard 2 attributes. }
function SidecarHasAnsweredFacts(const pDbPath: string): Boolean;
begin
  var Census: TEdgeCensus:= Default(TEdgeCensus);
  CountFacts(pDbPath, Census);
  Result:= Census.FactsAnswered > 0;
end;

function EdgeModeMismatch(const pWhat, pRecordedMode: string; pRecordedCoverage: Integer; const pRun: TEdgeCensus): string;
begin
  var Recorded: string:= if pRecordedMode = '' then EDGE_MODE_DL else pRecordedMode;
  if SameText(Recorded, pRun.Mode) then Exit('');
  var Cov: string:= if pRecordedCoverage >= 0 then Format(', facts coverage %d %%', [pRecordedCoverage]) else '';
  Result:= Format('%s was recorded with edges %s%s; this run reads edges %s (%s). A comparison across edge modes is ' +
    'refused: findings would differ by the DelphiLSP facts, not by the code. ', [pWhat, Recorded, Cov, pRun.Mode, pRun.Line]) +
    (if Recorded = EDGE_MODE_DL then 'Re-run with --dl-only, or record it again from a dl+lsp run.'
     else 'Run where the same DelphiLSP facts exist (drag-lint typefacts), or record it again with --dl-only.');
end;

{ The key guard 2 compares a finding by: rule, file, line and column -- not the message, which an lsp edge may change. }
function LintFindingKey(const pFinding: TLintFinding): string;
begin
  Result:= LowerCase(Format('%s|%s|%d|%d', [pFinding.RuleId, ExpandFileName(pFinding.FilePath), pFinding.StartLine, pFinding.StartCol]));
end;

function RunWithLspAttribution(const pArgs: TArgs; const pDbs: TArray<string>; const pRun: TFunc<TArgs, Integer>): Integer;
begin
  var Needed: Boolean:= False;
  if not (GDlOnlyEdgeShadow or GCollecting) then
  begin
    for var Db: string in pDbs do
    begin
      { one probe per index of the run (one, or a handful with --shared-db), not per row }
      Needed:= IndexHasLspEdges(Db) or SidecarHasAnsweredFacts(Db);
      if Needed then
      begin
        Break;
      end;
    end;
  end;
  if not Needed then Exit(pRun(pArgs));
  GDlKeys:= TDictionary<string, Boolean>.Create;
  try
    var DlArgs: TArgs:= pArgs;
    DlArgs.Quiet:= True;
    GCollecting:= True;
    GDlOnlyEdgeShadow:= True;
    try
      pRun(DlArgs);
    finally
      GDlOnlyEdgeShadow:= False;
      GCollecting:= False;
    end;
    Result:= pRun(pArgs);
  finally
    FreeAndNil(GDlKeys);
  end;
end;

procedure SetDlOnlyEdges(pOn: Boolean);
begin
  GDlOnlyEdgeShadow:= pOn;
end;

function CollectingDlFindings: Boolean;
begin
  Result:= GCollecting;
end;

procedure CollectDlFindings(const pFindings: TArray<TLintFinding>);
begin
  if GDlKeys = nil then Exit;
  for var F: TLintFinding in pFindings do GDlKeys.AddOrSetValue(LintFindingKey(F), True);
end;

function MarkLspFindings(var pFindings: TArray<TLintFinding>): Integer;
begin
  Result:= 0;
  if GCollecting or (GDlKeys = nil) then Exit;
  for var I: Integer:= 0 to High(pFindings) do
    if not GDlKeys.ContainsKey(LintFindingKey(pFindings[I])) then
    begin
      pFindings[I].Via:= RESOLVED_BY_LSP;
      Inc(Result);
    end;
end;

end.
