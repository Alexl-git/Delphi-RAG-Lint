unit DRagLint.V169.Sonar4;

{ Wave v169 (1.69) lane SONAR-4 -- two rules that read beyond one Pascal parse tree. No extraction change.

  secret-in-config-file (SQ-4, security, warning, CWE-798, ON): a line of a configuration file next to the sources
    (.ini .json .dproj .env .cfg .config .properties .yaml .yml) that holds a value with the shape of a well-known
    secret -- the SAME shape table as secret-literal-value (TSonar2Checks.IsSecretShaped: AWS key id, GitHub / Slack /
    Stripe / Google token, PEM private key header; documentation placeholders excluded). `lint <file>` scans one such
    file (the CLI hands it here instead of the Pascal parser); lint-all scans the config files in the folders of the
    walked sources and of --project (not recursive). Files over 1 MB and lock files are skipped. A config file has no
    comment syntax for a dl:ok marker: baseline the finding (--baseline) or move the secret out.

  sent-not-handled (G-71, project-wide, warning, ON, lint-all only): a protocol command (an enum value) this project
    SENDS -- names it in a routine that calls a routine of a transport unit (unit name Pipes.* / uPipe* / uBroadcast*,
    the transport units' own routines excluded) -- that the COUNTERPART index never names outside its transport units.
    The counterpart is the other side's project index, given explicitly as lint-all --counterpart-db <index> (the name
    and the definitions of `ask sent-not-handled`, so the chart and the rule agree). Without --counterpart-db the rule
    reports nothing: "never handled" cannot be told from "handled elsewhere". One finding per command, at its first
    send site (by path, line).

  Called only by DRagLint.V151.Dispatch (the ONE provider mechanism) and, for `lint <config file>`, by DRagLint.CLI.DoLint. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id SQ-4: a secret-shaped value in a configuration file.</summary>
  RULE_SECRET_IN_CONFIG = 'secret-in-config-file';  // dl:ok hardcoded-credential@97af -- REVIEWED 2026-12-14 v169 SONAR-4: the constant holds a rule id, not a credential
  /// <summary>Rule id G-71: a protocol command sent and never handled by the counterpart.</summary>
  RULE_SENT_NOT_HANDLED = 'sent-not-handled';

type
  /// <summary>The checks of lane SONAR-4, callable without a dispatch context.</summary>
  /// <remarks>Stateless; class methods only. Thread-safe as long as the stores passed in are.</remarks>
  TSonar4Checks = class
  public
    /// <summary>True when the file is a configuration file the secret scan reads.</summary>
    /// <param name="APath">Any path; only the name and extension are looked at.</param>
    /// <returns>True for .ini .json .dproj .env .cfg .config .properties .yaml .yml, except lock files
    /// (package-lock.json, *.lock.json).</returns>
    class function IsConfigFile(const APath: string): Boolean; static;
    /// <summary>The secret-shaped lines of one configuration text.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="AText">The whole file text.</param>
    /// <returns>One warning per line whose text has a secret shape (column 1); nil when none.</returns>
    class function ScanConfigText(const AFile, AText: string): TArray<TLintFinding>; static;
    /// <summary>Reads and scans one configuration file.</summary>
    /// <param name="AFile">The file.</param>
    /// <returns>The findings of ScanConfigText; nil when the file is missing or over 1 MB. A byte-order mark picks the
    /// encoding, else the system ANSI code page (never raises on odd bytes).</returns>
    class function ScanConfigFile(const AFile: string): TArray<TLintFinding>; static;
    /// <summary>The configuration files in the folders of a project's sources.</summary>
    /// <param name="ASourcePaths">The walked source files.</param>
    /// <param name="AProjectPath">The --project file, or ''.</param>
    /// <returns>Every IsConfigFile file directly in one of those folders, each once, sorted; nil when none.</returns>
    class function ConfigFilesBeside(const ASourcePaths: TArray<string>; const AProjectPath: string): TArray<string>; static;
    /// <summary>G-71: the commands the project sends and the counterpart never handles.</summary>
    /// <param name="AStore">The project index; must be a SQLite store.</param>
    /// <param name="ACounterpart">The counterpart project's index; must be a SQLite store.</param>
    /// <returns>One finding per command at its first send site; nil when either store is nil or not SQLite.</returns>
    class function SentNotHandled(const AStore, ACounterpart: ISymbolStore): TArray<TLintFinding>; static;
  end;

  /// <summary>Checker entry points of v169 lane SONAR-4; every method is called by TV151Dispatch.</summary>
  /// <remarks>Stateless; class methods only. No per-file, form or raw-bytes hook: the dispatch row passes NoFileCheck /
  /// NoBytesCheck (a .pas literal is secret-literal-value's).</remarks>
  TV169Sonar4Rules = class
  public
    /// <summary>Declares secret-in-config-file (security) and sent-not-handled (project-wide), both warning, ON.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>Called ONCE at start-up; must not touch files or stores.</remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Project-wide: the config files beside the sources, and sent-not-handled when the run has a counterpart.</summary>
    /// <param name="ACtx">The project; CounterpartStore nil = sent-not-handled is silent.</param>
    /// <returns>Findings of both rules this run reports; nil when none.</returns>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.SysUtils
  , System.IOUtils
  , System.StrUtils
  , System.Generics.Defaults
  , FireDAC.Comp.Client
  , DRagLint.Storage.SQLite
  , DRagLint.V165.Sonar2
  ;

const
  SEV_WARNING = 'warning';
  CONFIG_EXTENSIONS: array[0..8] of string = ('.ini', '.json', '.dproj', '.env', '.cfg', '.config', '.properties',
    '.yaml', '.yml');
  MAX_CONFIG_BYTES = 1024 * 1024;
  BOUNDARY_PATTERNS: array[0..2] of string = ('Pipes.%', 'uPipe%', 'uBroadcast%');
  MSG_SECRET = 'Value has the shape of a secret (key, token or private key) in a configuration file (CWE-798): ' +
    'anyone who can read the file or the repository has it -- read it from the environment or a vault';

class function TSonar4Checks.IsConfigFile(const APath: string): Boolean;
begin
  var LName: string:= ExtractFileName(APath);
  if SameText(LName, 'package-lock.json') or EndsText('.lock.json', LName) then
    Exit(False);
  Result:= MatchText(ExtractFileExt(LName), CONFIG_EXTENSIONS);
end;

class function TSonar4Checks.ScanConfigText(const AFile, AText: string): TArray<TLintFinding>;
begin
  Result:= nil;
  var LLines: TArray<string>:= AText.Split([#13#10, #10, #13]);
  for var I: Integer:= 0 to High(LLines) do
    if TSonar2Checks.IsSecretShaped(LLines[I]) then
    begin
      var F: TLintFinding:= Default(TLintFinding);
      F.RuleId:= RULE_SECRET_IN_CONFIG;
      F.Severity:= SEV_WARNING;
      F.FilePath:= AFile;
      F.StartLine:= I + 1;
      F.StartCol:= 1;
      F.EndLine:= I + 1;
      F.EndCol:= Length(LLines[I]) + 1;
      F.Message:= MSG_SECRET;
      Result:= Result + [F];
    end;
end;

class function TSonar4Checks.ScanConfigFile(const AFile: string): TArray<TLintFinding>;
begin
  Result:= nil;
  if not TFile.Exists(AFile) then
    Exit;
  if TFile.GetSize(AFile) > MAX_CONFIG_BYTES then
    Exit;
  var LBytes: TBytes:= TFile.ReadAllBytes(AFile);  // dl:ok taint-path-traversal@e1a7 -- REVIEWED 2026-12-15 v169 INT-ROLL6: a config file beside the project being linted (ConfigFilesBeside), read only, local input
  var LEnc: TEncoding:= nil;
  var LSkip: Integer:= TEncoding.GetBufferEncoding(LBytes, LEnc, TEncoding.Default);
  Result:= ScanConfigText(AFile, LEnc.GetString(LBytes, LSkip, Length(LBytes) - LSkip));
end;

class function TSonar4Checks.ConfigFilesBeside(const ASourcePaths: TArray<string>; const AProjectPath: string): TArray<string>;
begin
  Result:= nil;
  var LDirs: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create(TIStringComparer.Ordinal);
  var LFiles: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create(TIStringComparer.Ordinal);
  try
    for var P: string in ASourcePaths + [AProjectPath] do
      if P <> '' then
        LDirs.AddOrSetValue(ExtractFileDir(TPath.GetFullPath(P)), True);
    for var D: string in LDirs.Keys do
      if (D <> '') and TDirectory.Exists(D) then
        for var F: string in TDirectory.GetFiles(D) do
          if IsConfigFile(F) then
            LFiles.AddOrSetValue(F, True);
    Result:= LFiles.Keys.ToArray;
    TArray.Sort<string>(Result, TIStringComparer.Ordinal);
  finally
    LFiles.Free;
    LDirs.Free;
  end;
end;

{ The SQL predicate "file APathCol belongs to a transport unit" (the definition `ask sent-not-handled` uses). }
function BoundaryFileSql(const AFileCol: string): string;
begin
  var LLikes: TArray<string>:= nil;
  for var P: string in BOUNDARY_PATTERNS do
    LLikes:= LLikes + ['u.qualified_name LIKE ''' + P + ''''];
  Result:= AFileCol + ' IN (SELECT u.file_id FROM symbols u WHERE u.kind = ''unit'' AND (' + string.Join(' OR ', LLikes) + '))';
end;

{ Runs ASql on AStore and hands every row to AOnRow. }
procedure ForRows(const AStore: TSQLiteSymbolStore; const ASql: string; const AOnRow: TProc<TFDQuery>);
begin
  var Q: TFDQuery:= TFDQuery.Create(nil);
  try
    Q.Connection:= AStore.GetConnection;
    Q.SQL.Text:= ASql;
    Q.Open;
    while not Q.Eof do
    begin
      AOnRow(Q);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

class function TSonar4Checks.SentNotHandled(const AStore, ACounterpart: ISymbolStore): TArray<TLintFinding>;
begin
  Result:= nil;
  if (AStore = nil) or (ACounterpart = nil) or (AStore is not TSQLiteSymbolStore) or
     (ACounterpart is not TSQLiteSymbolStore) then
    Exit;
  var LNear: TSQLiteSymbolStore:= AStore as TSQLiteSymbolStore;
  var LFar: TSQLiteSymbolStore:= ACounterpart as TSQLiteSymbolStore;
  var LHandled: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  var LSeen: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  var LSenders: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  var LFirst: TList<TLintFinding>:= TList<TLintFinding>.Create;
  try
    ForRows(LFar,
      'SELECT DISTINCT LOWER(tgt.name) FROM refs r' +
      ' JOIN symbols tgt ON tgt.id = r.symbol_id AND tgt.kind = ''enum_value''',
      procedure(Q: TFDQuery) begin LHandled.AddOrSetValue(Q.Fields[0].AsString, True); end);
    ForRows(LNear,
      'SELECT tgt.name, f.path, r.start_line, r.start_col, r.enclosing_symbol_id FROM refs r' +
      ' JOIN symbols tgt ON tgt.id = r.symbol_id AND tgt.kind = ''enum_value''' +
      ' JOIN files f ON f.id = r.file_id' +
      ' WHERE NOT (' + BoundaryFileSql('r.file_id') + ')' +
      '   AND EXISTS (SELECT 1 FROM call_edges ce' +
      '        JOIN refs r2 ON r2.id = ce.ref_id JOIN symbols s ON s.id = ce.target_symbol_id' +
      '       WHERE r2.enclosing_symbol_id = r.enclosing_symbol_id AND r2.start_line = r.start_line' +
      '         AND ' + BoundaryFileSql('s.file_id') + ' AND ' + CallsOnlyEdgeSql('ce', LNear.HasCallEdgeKind) + ')' +
      ' ORDER BY LOWER(tgt.name), f.path, r.start_line, r.start_col',
      procedure(Q: TFDQuery)
      begin
        var LKey: string:= LowerCase(Q.Fields[0].AsString);
        if LHandled.ContainsKey(LKey) then
          Exit;
        var LSender: string:= LKey + #0 + Q.Fields[4].AsString;
        if not LSeen.ContainsKey(LSender) then
        begin
          LSeen.Add(LSender, True);
          var LCount: Integer;
          if not LSenders.TryGetValue(LKey, LCount) then LCount:= 0;
          LSenders.AddOrSetValue(LKey, LCount + 1);
        end;
        if (LFirst.Count > 0) and SameText(LFirst.Last.SymbolName, Q.Fields[0].AsString) then
          Exit;
        var F: TLintFinding:= Default(TLintFinding);
        F.RuleId:= RULE_SENT_NOT_HANDLED;
        F.Severity:= SEV_WARNING;
        F.SymbolName:= Q.Fields[0].AsString;
        F.FilePath:= Q.Fields[1].AsString;
        F.StartLine:= Q.Fields[2].AsInteger;
        F.StartCol:= Q.Fields[3].AsInteger;
        F.EndLine:= F.StartLine;
        F.EndCol:= F.StartCol + Length(F.SymbolName);
        LFirst.Add(F);
      end);
    for var F: TLintFinding in LFirst do
    begin
      var G: TLintFinding:= F;
      var LSent: Integer;
      if not LSenders.TryGetValue(LowerCase(F.SymbolName), LSent) then LSent:= 0;
      G.Message:= Format('Protocol command %s is sent here (%d sending routine(s)) but the counterpart index never ' +
        'handles it: the other side has no handler, or the command is dead', [F.SymbolName, LSent]);
      Result:= Result + [G];
    end;
  finally
    LFirst.Free;
    LSenders.Free;
    LSeen.Free;
    LHandled.Free;
  end;
end;

class procedure TV169Sonar4Rules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_SECRET_IN_CONFIG, 'security', SEV_WARNING, 'A line of a configuration file next to the ' +
    'sources (.ini, .json, .dproj, .env, .cfg, .config, .properties, .yaml) holds a value with the shape of a known ' +
    'secret (AWS key id, GitHub / Slack / Stripe / Google token, PEM private key header); documentation placeholders ' +
    'are not reported (CWE-798)', True));
  ADecls.Add(V151Rule(RULE_SENT_NOT_HANDLED, 'project-wide', SEV_WARNING, 'A protocol command (enum value) the ' +
    'project sends through a transport unit (Pipes.* / uPipe* / uBroadcast*) that the counterpart index never ' +
    'handles; lint-all with --counterpart-db <index> only', True));
end;

class function TV169Sonar4Rules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if ACtx.Wants(RULE_SECRET_IN_CONFIG) then
    for var LFile: string in TSonar4Checks.ConfigFilesBeside(ACtx.FilePaths, ACtx.ProjectPath) do
      Result:= Result + TSonar4Checks.ScanConfigFile(LFile);
  if (ACtx.CounterpartStore <> nil) and ACtx.Wants(RULE_SENT_NOT_HANDLED) then
    Result:= Result + TSonar4Checks.SentNotHandled(ACtx.Store, ACtx.CounterpartStore);
end;

end.
