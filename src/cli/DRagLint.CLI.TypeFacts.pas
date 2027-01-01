unit DRagLint.CLI.TypeFacts;

{ 2.2 LSPS01 (slice S1 of docs\superpowers\specs\2026-12-22-lsp-typed-rules-design.md): the `typefacts` verb.

  Reads the index, chooses the sites the index cannot type (never "every ref" by default), asks DelphiLSP a hover for
  each, falls back to a definition request only when the hover carries no declaration link, and stores the answers in
  the typefacts SIDECAR (DRagLint.LSP.TypeFactsStore). The index is read-only here. A re-run asks only the sites whose
  fact is missing or stale (file, declaration file, settings or DelphiLSP changed).

  Exit: 0 complete; 2 NOT CHECKED (no DelphiLSP, no .delphilsp.json, handshake failed, bad arguments); 3 INCOMPLETE
  (budget, --max-sites, timeouts, DelphiLSP gone after one restart). Never "clean" for a run that did not finish.
  A DelphiLSP crash while it shuts down (13.2 access-violates at offset 1419C5), after every site was answered, is
  COMPLETE (exit 0) with one stderr warning line; a crash before that stays INCOMPLETE (LSPAVEXIT24).
  A hover that fails (an error reply such as -32800 "Request removed" -- 13.2 drops the session's first hover while it loads
  the project -- or "Server not responding", or a timeout) is asked once more after the rest of its file; a site that still
  fails counts as error and stderr names it with DelphiLSP's reason (LSPINCOMPLETE24). }

interface

uses
    DRagLint.CLI.Common
  , DRagLint.LSP.Proxy.Facts
  ;

/// <summary>CLI entry of `typefacts`: reads the verb's own flags from ParamStr.</summary>
/// <param name="pArgs">The parsed common arguments.</param>
/// <returns>The exit code of RunTypeFacts; 2 for a usage error.</returns>
function RunTypeFactsVerb(const pArgs: TArgs): Integer;

/// <summary>2.2 LSPS8: the proxy's type-facts-on-save options for `lsp --proxy --typefacts-on-save`.</summary>
/// <param name="pArgs">The parsed arguments: the first --db is the project index the doubtful sites are read from.</param>
/// <param name="pWhy">Why the feature is off; '' when it is on.</param>
/// <returns>The options; a zeroed record (FactsPath '') when there is no usable index.</returns>
/// <remarks>The sidecar is --facts <file>, else the index's own (TypeFactsPathFor). The site source reads the index per save
/// and answers nothing while the index is older than the file on disk (its positions would not match the buffer).</remarks>
function MakeTypeFactsOnSave(const pArgs: TArgs; out pWhy: string): TProxyFactsOptions;

/// <summary>The project's member files: its main source (MainSource of a .dproj, else the project name + .dpr; the
/// project itself for a .dpr / .dpk) followed by every DCCReference / in '...' unit, lower-cased and made absolute.</summary>
/// <param name="pProject">Path of the .dproj, .dpr or .dpk; must exist and be readable.</param>
/// <returns>The absolute lower-case member paths, main source first.</returns>
/// <remarks>A .dproj with no MainSource element (FIXREGEX25B: the unmatched Groups[1] raised ERegularExpressionError) takes the
/// project's own name with the .dpr extension. TFile.ReadAllText raises when the project file cannot be read. No shared state.</remarks>
function ProjectMemberFiles(const pProject: string): TArray<string>;  // public for DLTester v250fixregex25b, which calls it directly

implementation

uses
  DRagLint.Core.CmdArgs, DRagLint.Core.Encoding, { TSourceFile }
    System.SysUtils
  , System.Classes
  , System.Generics.Collections
  , System.Generics.Defaults
  , System.IOUtils
  , System.JSON
  , System.RegularExpressions
  , System.Diagnostics
  , System.DateUtils
  , System.Math
  , DRagLint.Charts.Index
  , DRagLint.LSP.Proxy // dl:unit DRagLint.LSP.Proxy accepted -- ResolveDelphiLspPath and LSP_BITS_32 / LSP_BITS_64, as verify-index
  , DRagLint.LSP.VerifyClient
  , DRagLint.LSP.TypeFacts
  , DRagLint.LSP.TypeFactsStore
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V220.TypedFacts
  , DRagLint.V220.TypeOnlyFacts
  , DRagLint.V220.TypedRules2
  ;

type
  /// <summary>Raised for a bad typefacts argument (exit 2).</summary>
  ETypeFactsUsage = class(Exception);

  /// <summary>Which sites a run asks.</summary>
  /// <remarks>tsDoubtful = the index's untyped receivers in project code (spec 3.2 item 1); tsAll = every name ref of
  /// project code (measurement only); tsRules = tsDoubtful plus the positions the typed rules read (2.2 LSPS4, spec 3.2
  /// items 2 to 4: with-targets, cast operands, the sides of an assignment), found in the parse tree of each member unit;
  /// tsChains (2.4 LSPCHAINS24, opt-in) = tsDoubtful plus the member chains the index typed but could not bind (a
  /// receiver type, no symbol / external target / call edge / member access), minus inherited calls. No class asks
  /// the GetEnumerator / MoveNext / Current refs a for-in loop synthesizes (no identifier there to hover).</remarks>
  TTypeFactsSites = (tsDoubtful, tsAll, tsRules, tsChains);

  /// <summary>Options of one typefacts run; 0 / '' selects the default.</summary>
  TTypeFactsOptions = record
    /// <summary>The index DB (read-only).</summary>
    DbPath       : string;
    /// <summary>The .dproj or .dpr; its member units are "project code".</summary>
    ProjectPath  : string;
    /// <summary>The .delphilsp.json; '' = beside the project.</summary>
    ConfigPath   : string;
    /// <summary>The sidecar; '' = TypeFactsPathFor(DbPath).</summary>
    FactsPath    : string;
    /// <summary>DelphiLSP executable; '' = the installed Studio's.</summary>
    DelphiLspExe : string;
    /// <summary>32 or 64 (default 64).</summary>
    DelphiLspBits: Integer;
    /// <summary>LSP frame trace file; '' = none.</summary>
    TraceFile    : string;
    /// <summary>Which sites.</summary>
    Sites        : TTypeFactsSites;
    /// <summary>--sites-file: a list of file:line:col sites asked INSTEAD of the index's (--sites); '' = none.</summary>
    SitesFile    : string;
    /// <summary>Most sites asked in this run (0 = no cap); the rest count as unasked (INCOMPLETE).</summary>
    MaxSites     : Integer;
    /// <summary>Run budget in seconds (default 300).</summary>
    BudgetS      : Integer;
    /// <summary>Wait per request after the first (default 5000 ms).</summary>
    TimeoutMs    : Integer;
    /// <summary>Wait for the first request of a session (default 30000 ms).</summary>
    FirstTimeoutMs: Integer;
    /// <summary>Wait for initialize (default 60000 ms).</summary>
    HandshakeMs  : Integer;
    /// <summary>Hover requests in flight at once (default 1).</summary>
    InFlight     : Integer;
    /// <summary>Empty the sidecar first.</summary>
    Rebuild      : Boolean;
    /// <summary>Print the sites and stop; DelphiLSP is not started.</summary>
    DryRun       : Boolean;
    /// <summary>One JSON object instead of the summary line.</summary>
    Json         : Boolean;
  end;

  /// <summary>Counts of one run.</summary>
  TTypeFactsCounts = record
    /// <summary>Sites chosen from the index.</summary>
    Sites   : Integer;
    /// <summary>Hover requests sent.</summary>
    Asked   : Integer;
    /// <summary>Answered with a declaration line.</summary>
    Answered: Integer;
    /// <summary>Answered null / empty.</summary>
    Null    : Integer;
    /// <summary>Failed or timed out.</summary>
    Error   : Integer;
    /// <summary>Not asked: the site's line is gone or the file unreadable.</summary>
    Skipped : Integer;
    /// <summary>A valid fact was already stored.</summary>
    Cached  : Integer;
    /// <summary>A stored fact was stale and was asked again.</summary>
    Stale   : Integer;
    /// <summary>Not asked because of the budget, --max-sites or a lost DelphiLSP.</summary>
    Unasked : Integer;
    /// <summary>Definition requests sent (hover without a link).</summary>
    Definitions: Integer;
    /// <summary>DelphiLSP restarts.</summary>
    Restarts: Integer;
    /// <summary>Sites asked a second time because the first hover failed (an error reply such as -32800 "Request
    /// removed" or "Server not responding", or a timeout); a site is retried at most once (LSPINCOMPLETE24).</summary>
    Retried : Integer;
    /// <summary>Hovers DelphiLSP did not answer within --timeout-ms: not asked-and-answered, counted in Unasked and listed in the
    /// unasked --sites-file so a later run (a longer --timeout-ms) asks them again; no fact is stored for them.</summary>
    TimedOut: Integer;
  end;

const
  EXIT_NOT_CHECKED = 2;
  INDEX_SLACK_S = 2;   { seconds the index's file time may trail the disk's before a unit counts as not yet re-indexed }
  EXIT_INCOMPLETE  = 3;
  EXIT_CODE_HEX_DIGITS = 8;
  DEFAULT_BUDGET_S = 300;
  DEFAULT_TIMEOUT  = 5000;
  DEFAULT_FIRST_MS = 30000;
  DEFAULT_HANDSHAKE_MS = 60000;
  MAX_TIMEOUTS_IN_ROW = 3;
  MAX_FAILED_LINES = 20;   { stderr names at most this many unanswered sites }
  MS_PER_S = 1000;
  SITE_NAMES: array[TTypeFactsSites] of string = ('doubtful', 'all', 'rules', 'chains');
  SITES_FILE_NAME = 'file';   { sitesClass of a --sites-file run }
  LSP_TIMEOUT = 'timeout';    { the TLspVerifyClient error text of a request with no reply in time }
  STATE_COMPLETE = 'COMPLETE';
  STATE_INCOMPLETE = 'INCOMPLETE';
  STATE_NOT_CHECKED = 'NOT CHECKED';

type
  TSite = record
    Path: string;
    Line: Integer;
    Col : Integer;
    Name: string;
  end;

{ ---- pure ------------------------------------------------------------------------------- }

function TypeFactsSiteSqlAll(pSites: TTypeFactsSites): string; forward;

function TypeFactsSiteSql(pSites: TTypeFactsSites; const pOnlyPath: string = ''): string;
begin
  Result:= TypeFactsSiteSqlAll(pSites);
  if pOnlyPath <> '' then
    Result:= Result.Replace('WHERE r.inc_variant = 0 AND', 'WHERE r.inc_variant = 0 AND f.path = ''' + pOnlyPath.Replace('''', '''''') + ''' COLLATE NOCASE AND');
end;

function TypeFactsSiteSqlAll(pSites: TTypeFactsSites): string;
begin
  if pSites = tsAll then
    Exit('SELECT f.path AS path, r.start_line AS line, r.start_col AS col, MIN(r.name_text) AS name ' +
      'FROM refs r JOIN files f ON f.id = r.file_id ' +
      'WHERE r.inc_variant = 0 AND r.kind IN (''call'',''read'',''write'',''member-access'',''type_use'') ' +
      'GROUP BY f.path, r.start_line, r.start_col ORDER BY f.path, r.start_line, r.start_col');
  { tsChains drops the "the index typed the receiver" terms of the HAVING, so it is tsDoubtful plus the typed-unbound
    chains; inherited (DelphiLSP has no identifier to hover there) is left out of it. }
  Result:=
    'SELECT f.path AS path, r.start_line AS line, r.start_col AS col, r.name_text AS name ' +
    'FROM refs r JOIN files f ON f.id = r.file_id ' +
    'LEFT JOIN ref_receivers x ON x.ref_id = r.id ' +
    'WHERE r.inc_variant = 0 AND r.kind IN (''call'',''member-access'') AND COALESCE(r.receiver_text, '''') <> '''' ' +
    (if pSites = tsChains then 'AND r.receiver_text <> ''inherited'' ' else '') +
    'AND NOT (r.name_text IN (''GetEnumerator'',''MoveNext'',''Current'') AND EXISTS (SELECT 1 FROM refs g ' +
    'WHERE g.file_id = r.file_id AND g.start_line = r.start_line AND g.start_col = r.start_col AND g.kind = ''call'' ' +
    'AND g.name_text = ''MoveNext'')) ' +
    'GROUP BY r.file_id, r.start_line, r.start_col, r.name_text ' +
    'HAVING MAX(r.symbol_id IS NOT NULL OR r.external_target IS NOT NULL ' +
    (if pSites = tsChains then '' else 'OR COALESCE(r.receiver_type_text, '''') <> '''' ' +
    'OR EXISTS (SELECT 1 FROM ref_types t WHERE t.ref_id = x.receiver_ref_id) ') +
    'OR EXISTS (SELECT 1 FROM call_edges ce WHERE ce.ref_id = r.id) ' +
    'OR EXISTS (SELECT 1 FROM member_accesses ma WHERE ma.ref_id = r.id)) = 0 ' +
    'ORDER BY f.path, r.start_line, r.start_col';
end;

function ProjectMemberFiles(const pProject: string): TArray<string>;
var
  Text: string;
  Dir : string;
  Pat : string;
  Main: string;
begin
  Result:= nil;
  Dir:= ExtractFilePath(ExpandFileName(pProject));
  Text:= TSourceFile.ReadAllText(pProject);
  if SameText(ExtractFileExt(pProject), '.dproj') then
  begin
    Pat:= '<DCCReference\s+Include="([^"]+)"';
    { a .dproj without <MainSource> has no match, and Groups[1] of a failed match raises ERegularExpressionError }
    var MainMatch: TMatch:= TRegEx.Match(Text, '<MainSource>([^<]+)</MainSource>');
    Main:= if MainMatch.Success then MainMatch.Groups[1].Value else '';
    if Main = '' then Main:= ChangeFileExt(ExtractFileName(pProject), '.dpr');
    Result:= Result + [ExpandFileName(Dir + Main).ToLower];
  end
  else
  begin
    Pat:= '\bin\s+''([^'']+)''';
    Result:= Result + [ExpandFileName(pProject).ToLower];
  end;
  for var M: TMatch in TRegEx.Matches(Text, Pat, [roIgnoreCase]) do
    Result:= Result + [ExpandFileName(Dir + M.Groups[1].Value).ToLower];
end;

function TypeFactsSummary(const pState: string; const pCounts: TTypeFactsCounts): string;
begin
  Result:= Format('typefacts: %s sites=%d asked=%d answered=%d null=%d error=%d skipped=%d cached=%d stale=%d unasked=%d',
    [pState, pCounts.Sites, pCounts.Asked, pCounts.Answered, pCounts.Null, pCounts.Error, pCounts.Skipped, pCounts.Cached,
     pCounts.Stale, pCounts.Unasked]);
end;

{ 2.5 TYPEFACTSBUDGET25: the sites of one file side by side, so a run opens each file once per tier (the two rule collectors
  of --sites rules each walk every member, and a path can come in two spellings). Files keep the order of their first site;
  the sites of a file keep their order and take the file's first spelling.
  A position listed twice (a for-in loop gives GetEnumerator, MoveNext and Current one position) is kept once: the sidecar
  holds one fact per position. }
function GroupByFile(const pSites: TArray<TSite>): TArray<TSite>;
var
  Order : TDictionary<string, NativeInt>;
  Groups: TObjectList<TList<TSite>>;
  Seen  : TDictionary<string, Boolean>;
  Forms : TList<string>;
  Slot  : NativeInt;
  S     : TSite;
begin
  Result:= nil;
  Order:= TDictionary<string, NativeInt>.Create;
  Groups:= TObjectList<TList<TSite>>.Create(True);
  Seen:= TDictionary<string, Boolean>.Create;
  Forms:= TList<string>.Create;
  try
    for var X: TSite in pSites do
    begin
      var Key: string:= ExpandFileName(X.Path).ToLower;
      if not Seen.TryAdd(Format('%s|%d|%d', [Key, X.Line, X.Col]), True) then Continue;
      if not Order.TryGetValue(Key, Slot) then
      begin
        Slot:= Groups.Add(TList<TSite>.Create);
        Forms.Add(X.Path);
        Order.Add(Key, Slot);
      end;
      S:= X;
      S.Path:= Forms[Slot];
      Groups[Slot].Add(S);
    end;
    var N: Integer:= 0;
    for var G: TList<TSite> in Groups do
      Inc(N, G.Count);
    SetLength(Result, N);
    N:= 0;
    for var G: TList<TSite> in Groups do
    begin
      for var Y: TSite in G do
      begin
        Result[N]:= Y;
        Inc(N);
      end;
    end;
  finally
    Forms.Free;
    Seen.Free;
    Groups.Free;
    Order.Free;
  end;
end;

{ ---- the run ---------------------------------------------------------------------------- }

type
  { One collection run: the session, the sidecar and the counters. }
  TTypeFactsRun = class
  strict private
    FOpts     : TTypeFactsOptions;
    FStore    : TTypeFactsStore;
    FClient   : TLspVerifyClient;
    FExe      : string;
    FSett     : string;
    FSettHash : string;
    FLspVer   : string;
    FHashes   : TDictionary<string, string>;
    FWatch    : TStopwatch;
    FFirst    : Boolean;
    FInRow    : Integer;
    FLost     : Boolean;
    FBudgetHit: Boolean;
    FFailed   : TArray<string>;
    FUnaskedSites: TList<TSite>;
    function HashOf(const pPath: string): string;
    function IsValid(const pFact: TTypeFact): Boolean;
    function StartClient: string;
    function NextTimeout: Integer;
    class function HoverParams(const pUri: string; const pSite: TSite): TJSONObject; static;
    procedure Opened(const pUri, pText: string);
    procedure Closed(const pUri: string);
    procedure Take(var pFact: TTypeFact; pRes: TJSONValue; const pErr: string; pOk: Boolean);
    procedure AskSites(const pUri, pText: string; const pSites: TArray<TSite>; const pIdx: TArray<Integer>;
      var pFacts: TArray<TTypeFact>);
    procedure AskFile(const pSites: TArray<TSite>; const pText: string);
    procedure NoteTimeout(const pErr: string);
    function Recover: Boolean;
  public
    Counts: TTypeFactsCounts;
    StartError: string;
    /// <summary>One line per site still failed after its retry: "file(line,col) name: reason" (LSPINCOMPLETE24).</summary>
    property Failed: TArray<string> read FFailed;
    constructor Create(const pOpts: TTypeFactsOptions; const pExe, pSett: string);
    destructor Destroy; override;
    procedure Collect(const pSites: TArray<TSite>);
    /// <summary>Ends the DelphiLSP session (shutdown, exit, wait) and learns how the process left; safe to call twice.</summary>
    procedure EndSession;
    /// <summary>DelphiLSP's exit code when it crashed during or before EndSession; 0 = it left cleanly or was never started.</summary>
    function ShutdownCrashCode: Cardinal;
    property Lost: Boolean read FLost;
    property BudgetHit: Boolean read FBudgetHit;
    { 2.5 TYPEFACTSBUDGET25: the sites the budget, --max-sites or a lost DelphiLSP left unasked, in asking order }
    property UnaskedSites: TList<TSite> read FUnaskedSites;
    property Exe: string read FExe;
  end;

constructor TTypeFactsRun.Create(const pOpts: TTypeFactsOptions; const pExe, pSett: string);
begin
  inherited Create;
  FOpts:= pOpts;
  FExe:= pExe;
  FSett:= pSett;
  FSettHash:= TextHash(pSett);
  FLspVer:= LspIdentityOf(pExe);
  FHashes:= TDictionary<string, string>.Create;
  FUnaskedSites:= TList<TSite>.Create;
  FStore:= TTypeFactsStore.Create(pOpts.FactsPath);
  if pOpts.Rebuild then FStore.Clear;
  { what a later lint compares a fact against (spec 3.3): the settings file and the DelphiLSP the answers were given under }
  FStore.SetMeta('config_path', ExpandFileName(pOpts.ConfigPath));
  FStore.SetMeta('lsp_exe', pExe);
  FWatch:= TStopwatch.StartNew;
end;

destructor TTypeFactsRun.Destroy;
begin
  if FClient <> nil then
  begin
    FClient.Shutdown;
    FClient.Free;
  end;
  FStore.Free;
  FUnaskedSites.Free;
  FHashes.Free;
  inherited;
end;

procedure TTypeFactsRun.EndSession;
begin
  if Assigned(FClient) then
    FClient.Shutdown;
end;

function TTypeFactsRun.ShutdownCrashCode: Cardinal;
begin
  Result:= if Assigned(FClient) and FClient.CrashedAtShutdown then FClient.ExitCode else 0;
end;

function TTypeFactsRun.HashOf(const pPath: string): string;
begin
  if pPath = '' then Exit('');
  if not FHashes.TryGetValue(pPath.ToLower, Result) then
  begin
    Result:= FileContentHash(pPath);
    FHashes.Add(pPath.ToLower, Result);
  end;
end;

{ Spec 3.3: a fact counts only while the site file, the declaration file, the settings and the DelphiLSP still match.
  Error outcomes are never valid (they are asked again). }
function TTypeFactsRun.IsValid(const pFact: TTypeFact): Boolean;
begin
  var SameSession: Boolean:= (pFact.SettingsHash = FSettHash) and (pFact.LspVersion = FLspVer);
  var SameFiles: Boolean:= (pFact.FileHash = HashOf(pFact.FilePath)) and ((pFact.DeclPath = '') or (pFact.DeclHash = HashOf(pFact.DeclPath)));
  Result:= (pFact.Outcome <> tfoError) and SameSession and SameFiles;
end;

function TTypeFactsRun.StartClient: string;
begin
  FClient:= TLspVerifyClient.Create(FExe, FOpts.TraceFile);
  Result:= FClient.Handshake(FSett, ExtractFilePath(ExpandFileName(FOpts.ProjectPath)), FOpts.HandshakeMs);
  FFirst:= True;
  FInRow:= 0;
end;

function TTypeFactsRun.NextTimeout: Integer;
begin
  Result:= if FFirst then FOpts.FirstTimeoutMs else FOpts.TimeoutMs;
end;

class function TTypeFactsRun.HoverParams(const pUri: string; const pSite: TSite): TJSONObject;
var
  Doc   : TJSONObject;
  PosObj: TJSONObject;
begin
  Doc:= TJSONObject.Create;
  Doc.AddPair('uri', pUri);
  PosObj:= TJSONObject.Create;
  PosObj.AddPair('line', TJSONNumber.Create(pSite.Line - 1));
  PosObj.AddPair('character', TJSONNumber.Create(pSite.Col - 1));
  Result:= TJSONObject.Create;
  Result.AddPair('textDocument', Doc);
  Result.AddPair('position', PosObj);
end;

procedure TTypeFactsRun.Opened(const pUri, pText: string);
var
  Doc: TJSONObject;
  Par: TJSONObject;
begin
  Doc:= TJSONObject.Create;
  Doc.AddPair('uri', pUri);
  Doc.AddPair('languageId', 'delphi');
  Doc.AddPair('version', TJSONNumber.Create(1));
  Doc.AddPair('text', pText);
  Par:= TJSONObject.Create;
  Par.AddPair('textDocument', Doc);
  FClient.Notify('textDocument/didOpen', Par);
end;

procedure TTypeFactsRun.Closed(const pUri: string);
var
  Doc: TJSONObject;
  Par: TJSONObject;
begin
  Doc:= TJSONObject.Create;
  Doc.AddPair('uri', pUri);
  Par:= TJSONObject.Create;
  Par.AddPair('textDocument', Doc);
  FClient.Notify('textDocument/didClose', Par);
end;

procedure TTypeFactsRun.NoteTimeout(const pErr: string);
begin
  if pErr = LSP_TIMEOUT then Inc(FInRow) else FInRow:= 0;
end;

{ Spec 3.1: after 3 timeouts in a row or the process gone, restart once; the second time the run stops (INCOMPLETE). }
function TTypeFactsRun.Recover: Boolean;
begin
  Result:= (FInRow < MAX_TIMEOUTS_IN_ROW) and FClient.Alive;
  if Result then Exit;
  if Counts.Restarts > 0 then
  begin
    FLost:= True;
    Exit;
  end;
  Inc(Counts.Restarts);
  FClient.Shutdown;
  FreeAndNil(FClient);
  Result:= StartClient = '';
  if not Result then FLost:= True;
end;

procedure TTypeFactsRun.Take(var pFact: TTypeFact; pRes: TJSONValue; const pErr: string; pOk: Boolean);
begin
  if not pOk then
  begin
    { counted as an error once the site's last ask is in (AskFile), so a retry that answers is not an error }
    pFact.Outcome:= tfoError;
    pFact.Detail:= if pErr <> '' then pErr else 'no answer';
    Exit;
  end;
  FInRow:= 0;
  pFact.Detail:= '';
  if ParseHoverReply(pRes, pFact) then Inc(Counts.Answered) else Inc(Counts.Null);
end;

{ Asks the sites pIdx of the open document pUri, FOpts.InFlight at a time; a failed ask leaves its fact tfoError with the
  reason in Detail, a site never sent keeps Detail 'unasked'. A lost server is restarted once (Recover) and the document
  reopened. }
procedure TTypeFactsRun.AskSites(const pUri, pText: string; const pSites: TArray<TSite>; const pIdx: TArray<Integer>;
  var pFacts: TArray<TTypeFact>);
var
  Pending: TDictionary<Integer, Integer>;
  Next   : Integer;
  Id     : Integer;
  Res    : TJSONValue;
  Err    : string;
  Ok     : Boolean;
begin
  Pending:= TDictionary<Integer, Integer>.Create;
  try
    Next:= 0;
    while (Next <= High(pIdx)) or (Pending.Count > 0) do
    begin
      while (Next <= High(pIdx)) and (Pending.Count < FOpts.InFlight) and not FBudgetHit do  // dl:ok loop-control-flag@acee -- REVIEWED 2026-12-23 LSPINCOMPLETE24 (moved into AskSites, LSPS01 review stands): FBudgetHit is run state read by Collect and the exit code after this loop, not a loop-local flag
      begin
        if FWatch.ElapsedMilliseconds > Int64(FOpts.BudgetS) * MS_PER_S then
        begin
          FBudgetHit:= True;
          Break;
        end;
        if FClient.SendRequest('textDocument/hover', HoverParams(pUri, pSites[pIdx[Next]]), Id, Err) then
        begin
          Pending.Add(Id, pIdx[Next]);
          Inc(Counts.Asked);
          Inc(Next);
        end
        else if FClient.Alive then
        begin
          Take(pFacts[pIdx[Next]], nil, Err, False);
          Inc(Next);
        end
        else
        begin
          { the server is gone: restart once and ask this site again; a second loss stops the run (INCOMPLETE) }
          var Gone: Integer:= Counts.Restarts;
          if not Recover then Break;
          if Counts.Restarts > Gone then Opened(pUri, pText);
        end;
      end;
      if Pending.Count = 0 then Break;
      Ok:= FClient.AwaitAny(NextTimeout, Id, Res, Err);
      try
        var Slot: Integer;
        if Ok and Pending.TryGetValue(Id, Slot) then
        begin
          FFirst:= False;
          Pending.Remove(Id);
          Take(pFacts[Slot], Res, Err, Res <> nil);
        end
        else if not Ok then
        begin
          { a timeout or a dead server fails every request still in flight; a hover that timed out does not count as asked (2.5 TFQUAD25) }
          for var K in Pending.Values do Take(pFacts[K], nil, Err, False);
          if Err = LSP_TIMEOUT then Dec(Counts.Asked, Pending.Count);
          Pending.Clear;
          NoteTimeout(Err);
          var Before: Integer:= Counts.Restarts;
          if not Recover then Break;
          if Counts.Restarts > Before then Opened(pUri, pText);   { a new DelphiLSP has not seen the file }
        end;
      finally
        FreeAndNil(Res);
      end;
    end;
  finally
    Pending.Free;
  end;
end;

procedure TTypeFactsRun.AskFile(const pSites: TArray<TSite>; const pText: string);
var
  Facts: TArray<TTypeFact>;
  All  : TArray<Integer>;
  Again: TArray<Integer>;
  Res  : TJSONValue;
  Err  : string;
  Uri  : string;
begin
  Uri:= PathToUri(pSites[0].Path);
  SetLength(Facts, Length(pSites));
  SetLength(All, Length(pSites));
  for var i: Integer:= 0 to High(pSites) do
  begin
    All[i]:= i;
    Facts[i]:= Default(TTypeFact);
    Facts[i].FilePath:= pSites[i].Path;
    Facts[i].FileHash:= HashOf(pSites[i].Path);
    Facts[i].Line:= pSites[i].Line;
    Facts[i].Col:= pSites[i].Col;
    Facts[i].Name:= pSites[i].Name;
    Facts[i].SettingsHash:= FSettHash;
    Facts[i].LspVersion:= FLspVer;
    Facts[i].Outcome:= tfoError;
    Facts[i].Detail:= 'unasked';
  end;
  Opened(Uri, pText);
  AskSites(Uri, pText, pSites, All, Facts);
  { LSPINCOMPLETE24: DelphiLSP 13.2 answers the session's first hover -32800 "Request removed" while it loads the project,
    and now and then a hover "Server not responding"; both answer when asked again. Every failed site is asked ONCE more,
    after the rest of the file; what still fails is an error and is named in the report (Failed). A site that timed out
    both times has no answer: it is listed as unasked (2.5 TFQUAD25). }
  Again:= nil;
  for var i: Integer:= 0 to High(Facts) do
  begin
    if (Facts[i].Outcome = tfoError) and not SameStr(Facts[i].Detail, 'unasked') then
      Again:= Again + [i];
  end;
  if (Length(Again) > 0) and not FLost and not FBudgetHit and Assigned(FClient) then
  begin
    Inc(Counts.Retried, Length(Again));
    AskSites(Uri, pText, pSites, Again, Facts);
  end;
  { hovers without a declaration link: one definition each, synchronously }
  if not FLost then
    for var i: Integer:= 0 to High(Facts) do
      if (Facts[i].Outcome = tfoAnswered) and (Facts[i].DeclPath = '') then
      begin
        Inc(Counts.Definitions);
        if FClient.Request('textDocument/definition', HoverParams(Uri, pSites[i]), FOpts.TimeoutMs, Res, Err) then
        try
          ParseDefinitionReply(Res, Facts[i]);
        finally
          FreeAndNil(Res);
        end;
      end;
  if (FClient <> nil) and not FLost then Closed(Uri);
  FStore.BeginBatch;
  try
    for var i: Integer:= 0 to High(Facts) do
    begin
      { 2.5 TFQUAD25: a TIMEOUT is not an answer: the site stays unasked, is listed for the next run and stores no fact }
      var TimedOut: Boolean:= (Facts[i].Outcome = tfoError) and SameStr(Facts[i].Detail, LSP_TIMEOUT);
      if TimedOut then Inc(Counts.TimedOut);
      if TimedOut or SameStr(Facts[i].Detail, 'unasked') then
      begin
        Inc(Counts.Unasked);
        FUnaskedSites.Add(pSites[i]);
        Continue;
      end;
      if Facts[i].Outcome = tfoError then
      begin
        Inc(Counts.Error);
        FFailed:= FFailed + [Format('%s(%d,%d) %s: %s', [Facts[i].FilePath, Facts[i].Line, Facts[i].Col, Facts[i].Name, Facts[i].Detail])];
      end;
      Facts[i].DeclHash:= HashOf(Facts[i].DeclPath);
      FStore.Put(Facts[i]);
    end;
  finally
    FStore.EndBatch;
  end;
end;

procedure TTypeFactsRun.Collect(const pSites: TArray<TSite>);
var
  Fact  : TTypeFact;
  Todo  : TArray<TSite>;
  Group : TArray<TSite>;
  Lines : TArray<string>;
  Text  : string;
  i     : Integer;
  Cap   : Integer;
  Taken : Integer;
begin
  Counts.Sites:= Length(pSites);
  var Pick: TList<TSite>:= TList<TSite>.Create;
  try
    for var S: TSite in pSites do
    begin
      if FStore.Find(S.Path, S.Line, S.Col, Fact) then
      begin
        if IsValid(Fact) then
        begin
          Inc(Counts.Cached);
        end
        else
        begin
          Inc(Counts.Stale);
          Pick.Add(S);
        end;
      end
      else Pick.Add(S);
    end;
    Todo:= Pick.ToArray;   { RunTypeFacts grouped the sites by file (GroupByFile) }
  finally
    Pick.Free;
  end;
  Cap:= if FOpts.MaxSites > 0 then FOpts.MaxSites else MaxInt;
  Taken:= 0;
  i:= 0;
  while i <= High(Todo) do
  begin
    var Path: string:= Todo[i].Path;
    var First: Integer:= i;
    while (i <= High(Todo)) and SameText(Todo[i].Path, Path) do
    begin
      Inc(i);
    end;
    Group:= Copy(Todo, First, i - First);
    if FLost or FBudgetHit or (Taken >= Cap) then
    begin
      Inc(Counts.Unasked, Length(Group));
      FUnaskedSites.AddRange(Group);
      Continue;
    end;
    try
      Text:= TSourceFile.ReadAllText(Path);
      Lines:= Text.Replace(#13, '').Split([#10]);
    except
      on Exception do Lines:= nil;
    end;
    var Askable: TArray<TSite>:= nil;
    for var S in Group do
      if (S.Line < 1) or (S.Line > Length(Lines)) then Inc(Counts.Skipped)
      else if Taken >= Cap then
      begin
        Inc(Counts.Unasked);
        FUnaskedSites.Add(S);
      end
      else
      begin
        Askable:= Askable + [S];
        Inc(Taken);
      end;
    if Length(Askable) = 0 then Continue;
    if FClient = nil then
    begin
      StartError:= StartClient;
      if StartError <> '' then Exit;
    end;
    AskFile(Askable, Text);
  end;
end;

{ ---- setup ------------------------------------------------------------------------------ }

function Fail(const pState, pMsg: string; pCode: Integer): Integer;
begin
  Writeln(ErrOutput, 'typefacts: ', pState, ': ', pMsg);
  Result:= pCode;
end;

function SettingsOf(const pConfig: string): string;
begin
  Result:= SettingsJsonOf(pConfig);
end;

{ --sites rules: the places the typed schema rules judge (a FieldByName in a with body, a variable that holds a field), found in the
  member units of the project by the same collector the rules use. }
procedure CollectRuleSites(const pOpts: TTypeFactsOptions; pAcc: TList<TSite>);
var
  S: TSite;
begin
  for var M in ProjectMemberFiles(pOpts.ProjectPath) do
    if SameText(ExtractFileExt(M), '.pas') and TFile.Exists(M) then
    begin
      var Seen: TDictionary<Int64, Boolean>:= TDictionary<Int64, Boolean>.Create;
      try
        for var T in CollectTypedSites(M) do
        begin
          S.Path:= M;
          S.Line:= T.Line;
          S.Col:= T.Col;
          S.Name:= T.Name;
          if Seen.TryAdd(Int64(S.Line) * High(Integer) + S.Col, True) then pAcc.Add(S);
        end;
        { 2.2 LSPS5: the operands, Format arguments, Ord / ParamByName values and Free receivers of R5, R6, R11, R12, R13 }
        for var T2 in CollectTypedSites2(M) do
        begin
          S.Path:= M;
          S.Line:= T2.Line;
          S.Col:= T2.Col;
          S.Name:= T2.Name;
          if Seen.TryAdd(Int64(S.Line) * High(Integer) + S.Col, True) then pAcc.Add(S);
        end;
      finally
        Seen.Free;
      end;
    end;
end;

{ 2.5 TFQUAD25: the sites are gathered in a list (an array grown one element at a time copied itself for every site: 28k sites on ORM3 CLIENT). }
function RuleSites(const pOpts: TTypeFactsOptions): TArray<TSite>;
var
  Acc: TList<TSite>;
begin
  Acc:= TList<TSite>.Create;
  try
    CollectRuleSites(pOpts, Acc);
    Result:= Acc.ToArray;
  finally
    Acc.Free;
  end;
end;

{ 2.2 LSPS4: the doubtful sites plus the positions the typed rules read, from the parse tree of each member unit. A file keeps the
  path form the index rows used; a position already asked is not added twice. }
function AddRuleSites(const pSites: TArray<TSite>; const pMembers: TArray<string>): TArray<TSite>;
var
  Seen : TDictionary<string, Boolean>;
  Forms: TDictionary<string, string>;
  Acc  : TList<TSite>;
  S    : TSite;
begin
  Acc:= TList<TSite>.Create;
  Acc.AddRange(pSites);
  Seen:= TDictionary<string, Boolean>.Create;
  Forms:= TDictionary<string, string>.Create;
  try
    for var X in pSites do
    begin
      Seen.AddOrSetValue(Format('%s|%d|%d', [X.Path.ToLower, X.Line, X.Col]), True);
      Forms.TryAdd(X.Path.ToLower, X.Path);
    end;
    for var M in pMembers do
    begin
      if not (TFile.Exists(M) and (SameText(ExtractFileExt(M), '.pas') or SameText(ExtractFileExt(M), '.dpr'))) then Continue;
      var PF: TParsedFile:= TAstParseCache.Get(M);
      if (PF.Tree = nil) or (PF.Src = nil) then Continue;
      for var R: TTypedRuleSite in TypedRuleSites(PF.Src, PF.Tree.RootNode) do
      begin
        S.Path:= if Forms.ContainsKey(M.ToLower) then Forms[M.ToLower] else M;
        S.Line:= R.Line;
        S.Col:= R.Col;
        S.Name:= R.Name;
        if Seen.TryAdd(Format('%s|%d|%d', [M.ToLower, S.Line, S.Col]), True) then Acc.Add(S);
      end;
    end;
    Result:= Acc.ToArray;
  finally
    Acc.Free;
    Forms.Free;
    Seen.Free;
  end;
end;

{ 2.3 TFSITES23: one `file:line:col` line of --sites-file. The path may hold ':' (C:\x.pas:12:5), so the numbers are split from the right. }
function ParseSiteLine(const pLine, pProjDir: string; const pMembers: TDictionary<string, Boolean>; out pSite: TSite): string;  // dl:ok too-many-exit-points@23c9 -- REVIEWED 2026-12-23 TFSITES23/TFLIBSITE23: a guard chain, one Exit per distinct refusal reason of a list line
var
  P2, P1  : Integer;
  Src     : TArray<string>;
  Full    : string;
  B, E    : Integer;
begin
  Result:= '';
  P2:= pLine.LastDelimiter(':') + 1;
  P1:= if P2 > 1 then pLine.Substring(0, P2 - 1).LastDelimiter(':') + 1 else 0;
  if (P1 < 2) or not TryStrToInt(pLine.Substring(P1, P2 - P1 - 1), pSite.Line) or not TryStrToInt(pLine.Substring(P2), pSite.Col)
    or (pSite.Line < 1) or (pSite.Col < 1) then
    Exit('not file:line:col (line and col count from 1)');
  Full:= ExpandFileName(pLine.Substring(0, P1 - 1));
  if not TFile.Exists(Full) then Exit('file not found: ' + Full);
  { 2.3 TFLIBSITE23: a file outside the project folder is a library / third-party source and is asked (DelphiLSP opens it with the project search path); a non-member inside the folder is still a typo. }
  if not pMembers.ContainsKey(Full.ToLower) and Full.ToLower.StartsWith(pProjDir.ToLower) then Exit('not a member unit of the project: ' + Full);
  try
    Src:= TSourceFile.ReadAllText(Full).Replace(#13, '').Split([#10]);
  except
    on E2: Exception do Exit('cannot read ' + Full + ': ' + E2.Message);
  end;
  if pSite.Line > Length(Src) then Exit(Format('%s has only %d lines', [Full, Length(Src)]));
  B:= pSite.Col;
  if B > Length(Src[pSite.Line - 1]) then Exit('column is past the end of the line');
  if not CharInSet(Src[pSite.Line - 1][B], ['A'..'Z', 'a'..'z', '0'..'9', '_']) then Exit('no identifier at that position');
  E:= B;
  while (B > 1) and CharInSet(Src[pSite.Line - 1][B - 1], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do Dec(B);
  while (E < Length(Src[pSite.Line - 1])) and CharInSet(Src[pSite.Line - 1][E + 1], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do Inc(E);
  pSite.Path:= Full;
  pSite.Name:= Src[pSite.Line - 1].Substring(B - 1, E - B + 1);
end;

{ 2.3 TFSITES23: the sites of --sites-file; raises ETypeFactsUsage naming the first bad line. Sorted by path so Collect groups a file. }
function LoadSitesFile(const pOpts: TTypeFactsOptions): TArray<TSite>;
var
  Members: TDictionary<string, Boolean>;
  Seen   : TDictionary<string, Boolean>;
  Acc    : TList<TSite>;
  Lines  : TArray<string>;
  S      : TSite;
  Why    : string;
begin
  Result:= nil;
  if not TFile.Exists(pOpts.SitesFile) then
    raise ETypeFactsUsage.Create('--sites-file not found: ' + pOpts.SitesFile);
  try
    Lines:= TSourceFile.ReadAllLines(pOpts.SitesFile);
  except
    on E: Exception do Exception.RaiseOuterException(ETypeFactsUsage.Create('cannot read --sites-file ' + pOpts.SitesFile + ': ' + E.Message));
  end;
  Members:= TDictionary<string, Boolean>.Create;
  Seen:= TDictionary<string, Boolean>.Create;
  Acc:= TList<TSite>.Create;
  try
    for var M in ProjectMemberFiles(pOpts.ProjectPath) do Members.AddOrSetValue(M.ToLower, True);
    for var i: Integer:= 0 to High(Lines) do
    begin
      if Lines[i].Trim = '' then Continue;
      Why:= ParseSiteLine(Lines[i].Trim, IncludeTrailingPathDelimiter(ExtractFilePath(ExpandFileName(pOpts.ProjectPath))), Members, S);
      if Why <> '' then
        raise ETypeFactsUsage.CreateFmt('--sites-file %s line %d (%s): %s', [pOpts.SitesFile, i + 1, Lines[i].Trim, Why]);
      if Seen.TryAdd(Format('%s|%d|%d', [S.Path.ToLower, S.Line, S.Col]), True) then Acc.Add(S);
    end;
    Result:= Acc.ToArray;
  finally
    Acc.Free;
    Seen.Free;
    Members.Free;
  end;
  if Length(Result) = 0 then raise ETypeFactsUsage.Create('--sites-file lists no sites: ' + pOpts.SitesFile);
  TArray.Sort<TSite>(Result, TComparer<TSite>.Construct(
    function(const pA, pB: TSite): Integer
    begin
      Result:= CompareText(pA.Path, pB.Path);
      if Result = 0 then Result:= pA.Line - pB.Line;
      if Result = 0 then Result:= pA.Col - pB.Col;
    end));
end;

function LoadSites(const pOpts: TTypeFactsOptions): TArray<TSite>;
var
  Idx    : TChartsIndex;
  Rows   : TObjectList<TIndexRow>;
  Members: TDictionary<string, Boolean>;
  Acc    : TList<TSite>;
  S      : TSite;
begin
  Result:= nil;
  Members:= TDictionary<string, Boolean>.Create;
  Acc:= TList<TSite>.Create;
  Idx:= TChartsIndex.Create(pOpts.DbPath);
  try
    var Members2: TArray<string>:= ProjectMemberFiles(pOpts.ProjectPath);
    for var M in Members2 do Members.AddOrSetValue(M, True);
    Rows:= Idx.Query(TypeFactsSiteSql(pOpts.Sites));
    try
      for var R in Rows do
      begin
        S.Path:= R.S('path');
        if not Members.ContainsKey(ExpandFileName(S.Path).ToLower) then Continue;  { third-party / library: never asked }
        S.Line:= R.I('line');
        S.Col:= R.I('col');
        S.Name:= R.S('name');
        Acc.Add(S);
      end;
    finally
      Rows.Free;
    end;
    Result:= GroupByFile(Acc.ToArray);
    if pOpts.Sites = tsRules then
    begin
      var Doubtful: Integer:= Length(Result);
      { INT22: --sites rules = the doubtful sites + the typed rule positions (LSPS4) + the schema rule sites (LSPS3 / LSPS5) }
      Result:= AddRuleSites(Result, Members2);
      var Have: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
      try
        for var X in Result do Have.AddOrSetValue(Format('%s|%d|%d', [X.Path.ToLower, X.Line, X.Col]), True);
        Acc.Clear;
        Acc.AddRange(Result);
        for var X in RuleSites(pOpts) do
          if Have.TryAdd(Format('%s|%d|%d', [X.Path.ToLower, X.Line, X.Col]), True) then Acc.Add(X);
        Result:= Acc.ToArray;
      finally
        Have.Free;
      end;
      { 2.5 TYPEFACTSBUDGET25: every doubtful site first (they drive call binding), then the rule sites of each file together }
      Result:= Copy(Result, 0, Doubtful) + GroupByFile(Copy(Result, Doubtful, MaxInt));
    end;
  finally
    Idx.Free;
    Acc.Free;
    Members.Free;
  end;
end;

{ 2.5 TYPEFACTSBUDGET25: the class of the sites asked -- "file" under --sites-file (the --sites value is not used then). }
function SitesClassOf(const pOpts: TTypeFactsOptions): string;
begin
  Result:= if pOpts.SitesFile <> '' then SITES_FILE_NAME else SITE_NAMES[pOpts.Sites];
end;

{ 2.5 TYPEFACTSBUDGET25: the --sites-file list of the sites a run left unasked, beside the sidecar. }
function UnaskedPathFor(const pFactsPath: string): string;
begin
  Result:= ChangeFileExt(pFactsPath, '.unasked.txt');
end;

{ 2.5 TYPEFACTSBUDGET25: writes the unasked sites as `file:line:col` lines (a --sites-file, in asking order) and returns the
  list's path; with none, removes a list an earlier run left and returns ''. }
function WriteUnaskedList(const pFactsPath: string; const pSites: TArray<TSite>): string;
var
  Lines: TStringList;
begin
  Result:= UnaskedPathFor(pFactsPath);
  if Length(pSites) = 0 then
  begin
    System.SysUtils.DeleteFile(Result);   { False when there was none: nothing to undo }
    Exit('');
  end;
  Lines:= TStringList.Create;
  try
    for var S: TSite in pSites do
      Lines.Add(Format('%s:%d:%d', [ExpandFileName(S.Path), S.Line, S.Col]));
    Lines.WriteBOM:= False;
    Lines.SaveToFile(Result, TEncoding.UTF8);
  finally
    Lines.Free;
  end;
end;

procedure Report(const pOpts: TTypeFactsOptions; const pState, pExe, pUnaskedFile: string; const pCounts: TTypeFactsCounts; pMs: Int64);
var
  Doc: TJSONObject;
begin
  if not pOpts.Json then
  begin
    Writeln(TypeFactsSummary(pState, pCounts));
    Writeln(Format('typefacts: facts=%s definitions=%d restarts=%d retried=%d in-flight=%d ms=%d',
      [pOpts.FactsPath, pCounts.Definitions, pCounts.Restarts, pCounts.Retried, pOpts.InFlight, pMs]));
    Exit;
  end;
  Doc:= TJSONObject.Create;
  try
    Doc.AddPair('verb', 'typefacts');
    Doc.AddPair('state', pState);
    Doc.AddPair('sitesClass', SitesClassOf(pOpts));
    Doc.AddPair('facts', pOpts.FactsPath);
    Doc.AddPair('unaskedFile', pUnaskedFile);
    Doc.AddPair('delphiLsp', pExe);
    for var P in [TPair<string, Integer>.Create('sites', pCounts.Sites), TPair<string, Integer>.Create('asked', pCounts.Asked),
      TPair<string, Integer>.Create('answered', pCounts.Answered), TPair<string, Integer>.Create('null', pCounts.Null),
      TPair<string, Integer>.Create('error', pCounts.Error), TPair<string, Integer>.Create('skipped', pCounts.Skipped),
      TPair<string, Integer>.Create('cached', pCounts.Cached), TPair<string, Integer>.Create('stale', pCounts.Stale),
      TPair<string, Integer>.Create('unasked', pCounts.Unasked), TPair<string, Integer>.Create('timedOut', pCounts.TimedOut),
      TPair<string, Integer>.Create('definitions', pCounts.Definitions), TPair<string, Integer>.Create('restarts', pCounts.Restarts),
      TPair<string, Integer>.Create('retried', pCounts.Retried), TPair<string, Integer>.Create('inFlight', pOpts.InFlight)] do
      Doc.AddPair(P.Key, TJSONNumber.Create(P.Value));
    Doc.AddPair('ms', TJSONNumber.Create(pMs));
    Writeln(Doc.ToJSON);
  finally
    Doc.Free;
  end;
end;

function RunTypeFacts(const pOpts: TTypeFactsOptions): Integer;  // dl:ok too-many-exit-points@f6b9 -- REVIEWED 2026-12-23 TFSITES23: a guard chain, one Exit per distinct NOT CHECKED reason (index, project, settings file, settings object, executable, sidecar, start)
var
  Opts : TTypeFactsOptions;
  Sites: TArray<TSite>;
  Sett : string;
  Exe  : string;
  Run  : TTypeFactsRun;
  State: string;
  Watch: TStopwatch;
begin
  Watch:= TStopwatch.StartNew;
  Opts:= pOpts;
  if Opts.BudgetS <= 0 then Opts.BudgetS:= DEFAULT_BUDGET_S;
  if Opts.TimeoutMs <= 0 then Opts.TimeoutMs:= DEFAULT_TIMEOUT;
  { an explicit --timeout-ms holds for the first request too; the default gives the first one 30 s (project load) }
  if Opts.FirstTimeoutMs <= 0 then Opts.FirstTimeoutMs:= if pOpts.TimeoutMs > 0 then Opts.TimeoutMs else DEFAULT_FIRST_MS;
  if Opts.HandshakeMs <= 0 then Opts.HandshakeMs:= DEFAULT_HANDSHAKE_MS;
  if Opts.InFlight <= 0 then Opts.InFlight:= 1;
  if (Opts.DbPath = '') or not TFile.Exists(Opts.DbPath) then
    Exit(Fail(STATE_NOT_CHECKED, 'index not found: ' + Opts.DbPath, EXIT_NOT_CHECKED));
  if (Opts.ProjectPath = '') or not TFile.Exists(Opts.ProjectPath) then
    Exit(Fail(STATE_NOT_CHECKED, 'give --project <x.dproj|x.dpr>: its member units are the code that is asked', EXIT_NOT_CHECKED));
  if Opts.FactsPath = '' then Opts.FactsPath:= TypeFactsPathFor(Opts.DbPath);
  if Opts.SitesFile <> '' then
    try
      Sites:= LoadSitesFile(Opts);
    except
      on E: ETypeFactsUsage do Exit(Fail('usage', E.Message, EXIT_NOT_CHECKED));
    end;
  try
    if Opts.SitesFile = '' then Sites:= LoadSites(Opts);
  except
    on E: Exception do Exit(Fail(STATE_NOT_CHECKED, 'cannot read the index: ' + E.Message, EXIT_NOT_CHECKED));
  end;
  if Opts.DryRun then
  begin
    var C: TTypeFactsCounts:= Default(TTypeFactsCounts);
    C.Sites:= Length(Sites);
    for var S in Sites do Writeln(Format('%s(%d,%d) %s', [S.Path, S.Line, S.Col, S.Name]));
    Report(Opts, 'DRY RUN', '', '', C, Watch.ElapsedMilliseconds);
    Exit(0);
  end;
  if Opts.ConfigPath = '' then Opts.ConfigPath:= ChangeFileExt(Opts.ProjectPath, '.delphilsp.json');
  if not TFile.Exists(Opts.ConfigPath) then
    Exit(Fail(STATE_NOT_CHECKED, 'no .delphilsp.json: ' + Opts.ConfigPath +
      ' -- open the project once in RAD Studio (it writes the file), or give --delphi-lsp-config <file>', EXIT_NOT_CHECKED));
  try
    Sett:= SettingsOf(Opts.ConfigPath);
  except
    on E: Exception do Exit(Fail(STATE_NOT_CHECKED, 'cannot read ' + Opts.ConfigPath + ': ' + E.Message, EXIT_NOT_CHECKED));
  end;
  if Sett = '' then Exit(Fail(STATE_NOT_CHECKED, 'no "settings" object in ' + Opts.ConfigPath, EXIT_NOT_CHECKED));
  Exe:= ResolveDelphiLspPath(Opts.DelphiLspExe, if Opts.DelphiLspBits = LSP_BITS_32 then LSP_BITS_32 else LSP_BITS_64);
  if (Exe = '') or not TFile.Exists(Exe) then
    Exit(Fail(STATE_NOT_CHECKED, 'no DelphiLSP: ' + (if Exe <> '' then Exe else Opts.DelphiLspExe) +
      ' not found (typed facts need RAD Studio''s DelphiLSP.exe; give --delphi-lsp <exe>)', EXIT_NOT_CHECKED));
  try
    Run:= TTypeFactsRun.Create(Opts, Exe, Sett);
  except
    on E: Exception do Exit(Fail(STATE_NOT_CHECKED, 'cannot open ' + Opts.FactsPath + ': ' + E.Message, EXIT_NOT_CHECKED));
  end;
  try
    Run.Collect(Sites);
    Run.EndSession;
    if Run.StartError <> '' then
      Exit(Fail(STATE_NOT_CHECKED, 'DelphiLSP did not start: ' + Run.StartError, EXIT_NOT_CHECKED));
    State:= if Run.Lost or Run.BudgetHit or (Run.Counts.Unasked > 0) or (Run.Counts.Error > 0) then STATE_INCOMPLETE
      else STATE_COMPLETE;
    var Listed: string:= WriteUnaskedList(Opts.FactsPath, Run.UnaskedSites.ToArray);
    Report(Opts, State, Exe, Listed, Run.Counts, Watch.ElapsedMilliseconds);
    if Run.BudgetHit then Writeln(ErrOutput, 'typefacts: budget of ', Opts.BudgetS, ' s reached; run again to ask the rest');
    if Listed <> '' then
      Writeln(ErrOutput, Format('typefacts: %d site(s) not asked, listed in %s (a --sites-file); a re-run asks them, answered sites are kept',
        [Run.UnaskedSites.Count, Listed]));
    if Run.Lost then Writeln(ErrOutput, 'typefacts: DelphiLSP stopped answering after one restart');
    { LSPINCOMPLETE24: name every site that has no fact after its retry, with DelphiLSP's reason }
    for var i: Integer:= 0 to Min(High(Run.Failed), MAX_FAILED_LINES - 1) do
      Writeln(ErrOutput, 'typefacts: not answered (asked twice): ', Run.Failed[i]);
    if Length(Run.Failed) > MAX_FAILED_LINES then
      Writeln(ErrOutput, 'typefacts: ... and ', Length(Run.Failed) - MAX_FAILED_LINES, ' more sites not answered');
    { LSPAVEXIT24: DelphiLSP 13.2 access-violates while it shuts down. A crash AFTER every site was answered leaves the run COMPLETE;
      only a loss before that (Lost, unasked or failed sites) makes it INCOMPLETE, as above. }
    if SameText(State, STATE_COMPLETE) and (Run.ShutdownCrashCode <> 0) then
    begin
      Writeln(ErrOutput, 'typefacts: warning: DelphiLSP crashed at shutdown (exit code 0x', IntToHex(Run.ShutdownCrashCode, EXIT_CODE_HEX_DIGITS),
        ') after every site was answered; the run is COMPLETE');
    end;
    Result:= if State = STATE_COMPLETE then 0 else EXIT_INCOMPLETE;
  finally
    Run.Free;
  end;
end;

{ ---- CLI entry -------------------------------------------------------------------------- }

function FlagValue(const pFlag: string; out pValue: string): Boolean;
begin
  Result:= False;
  pValue:= '';
  for var i: Integer:= 1 to ParamCount - 1 do
    if ParamStr(i) = pFlag then
    begin
      pValue:= ParamStr(i + 1);
      Exit(True);
    end;
end;

function FlagInt(const pFlag: string): Integer;
var
  Text: string;
begin
  Result:= 0;
  if not FlagValue(pFlag, Text) then Exit;
  if not TryStrToInt(Text, Result) or (Result < 0) then
    raise ETypeFactsUsage.CreateFmt('%s must be a whole number of at least 0, got: %s', [pFlag, Text]);
end;

function RunTypeFactsVerb(const pArgs: TArgs): Integer;
var
  Opts: TTypeFactsOptions;
  Text: string;
begin
  Opts:= Default(TTypeFactsOptions);
  Opts.DbPath:= pArgs.DbPath;
  Opts.ProjectPath:= pArgs.ProjectPath;
  Opts.DelphiLspExe:= pArgs.LspDelphiExe;
  Opts.DelphiLspBits:= pArgs.LspDelphiBits;
  Opts.TraceFile:= pArgs.LspTraceFile;
  Opts.Rebuild:= pArgs.Rebuild;
  Opts.DryRun:= pArgs.DryRun;
  Opts.Json:= pArgs.AsJson or SameText(pArgs.Format, 'json');
  try
    Opts.TimeoutMs:= FlagInt('--timeout-ms');
    if (Opts.TimeoutMs = 0) and FlagValue('--timeout-ms', Text) then
      raise ETypeFactsUsage.Create('--timeout-ms must be a whole number of milliseconds, 1 or more, got: ' + Text);
    Opts.MaxSites:= FlagInt('--max-sites');
    if FlagValue('--budget-s', Text) and (StrToIntDef(Text, 0) < 1) then
      raise ETypeFactsUsage.Create('--budget-s must be a whole number of seconds, 1 or more, got: ' + Text);
    Opts.BudgetS:= FlagInt('--budget-s');
    Opts.InFlight:= FlagInt('--in-flight');
    FlagValue('--delphi-lsp-config', Opts.ConfigPath);
    FlagValue('--facts', Opts.FactsPath);
    FlagValue('--sites-file', Opts.SitesFile);
    if (Opts.SitesFile <> '') and FlagValue('--sites', Text) then
      raise ETypeFactsUsage.Create('--sites-file replaces --sites: give one of them');
    if FlagValue('--sites', Text) then
    begin
      if SameText(Text, 'all') then Opts.Sites:= tsAll
      else if SameText(Text, 'rules') then Opts.Sites:= tsRules
      else if SameText(Text, 'doubtful') then Opts.Sites:= tsDoubtful
      else if SameText(Text, 'chains') then Opts.Sites:= tsChains  // dl:ok missing-begin-end@99b0 -- REVIEWED 2026-12-22 LSPCHAINS24: one arm of the verb's single-statement else-if value chain; one bracketed arm alone would break the chain's shape
      else raise ETypeFactsUsage.Create('--sites takes doubtful, chains, rules or all, got: ' + Text);
    end;
  except
    on E: ETypeFactsUsage do Exit(Fail('usage', E.Message, EXIT_NOT_CHECKED));
  end;
  Result:= RunTypeFacts(Opts);
end;

{ ---- the proxy's save collection --------------------------------------------------------- }

{ The doubtful sites of one saved unit, read from the index; none while the index is older than the file. }
function SitesOfSavedUnit(const pDb, pPath: string): TArray<TLspFactSite>;
var
  Idx : TChartsIndex;
  Rows: TObjectList<TIndexRow>;
  Site: TLspFactSite;
begin
  Result:= nil;
  Idx:= TChartsIndex.Create(pDb);
  try
    Rows:= Idx.Query('SELECT mtime_unix AS m FROM files WHERE path = ''' + pPath.Replace('''', '''''') + ''' COLLATE NOCASE');
    try
      if (Rows.Count = 0) or (DateTimeToUnix(TFile.GetLastWriteTimeUtc(pPath), True) > Rows[0].I('m') + INDEX_SLACK_S) then Exit;
    finally
      Rows.Free;
    end;
    Rows:= Idx.Query(TypeFactsSiteSql(tsDoubtful, pPath));
    try
      for var R in Rows do
      begin
        Site.Line:= R.I('line');
        Site.Col:= R.I('col');
        Site.Name:= R.S('name');
        Result:= Result + [Site];
      end;
    finally
      Rows.Free;
    end;
  finally
    Idx.Free;
  end;
end;

function MakeTypeFactsOnSave(const pArgs: TArgs; out pWhy: string): TProxyFactsOptions;
var
  Db: string;
begin
  Result:= Default(TProxyFactsOptions);
  pWhy:= '';
  if Length(pArgs.DbPaths) = 0 then
  begin
    pWhy:= 'give the project index with --db <file>';
    Exit;
  end;
  Db:= ExpandFileName(pArgs.DbPaths[0]);
  if not TFile.Exists(Db) then
  begin
    pWhy:= 'index not found: ' + Db;
    Exit;
  end;
  if not FlagValue('--facts', Result.FactsPath) then Result.FactsPath:= TypeFactsPathFor(Db);
  Result.BudgetMs:= pArgs.LspTypeFactsBudgetMs;
  Result.Sites:=
    function(const pPath: string): TArray<TLspFactSite>
    begin
      Result:= SitesOfSavedUnit(Db, pPath);
    end;
end;

end.