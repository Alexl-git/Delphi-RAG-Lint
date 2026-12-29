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
    SENDS and the COUNTERPART index never names. Both definitions live in DRagLint.Storage.ProtocolCommands.SentCommands,
    which `ask sent-not-handled` calls too, so the chart and the rule agree. The counterpart is the other side's project
    index, given explicitly as lint-all --counterpart-db <index>. Without --counterpart-db the rule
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
  /// <summary>The findings of one file.</summary>
  /// <param name="AFile">The file.</param>
  /// <returns>nil when it has none.</returns>
  TFileScan = reference to function(const AFile: string): TArray<TLintFinding>;

  /// <summary>The checks of lane SONAR-4, callable without a dispatch context.</summary>
  /// <remarks>
  /// Stateless; class methods only. Thread-safe as long as the stores passed in are.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), DRagLint.V169.Sonar4.TV169Sonar4Rules.CheckProject (DRagLint.V169.Sonar4.pas), DRagLint.V210.SecretFiles.TV210SecretFilesRules.CheckProject (DRagLint.V210.SecretFiles.pas)</para>
  /// <para>Used in units: DRagLint.CLI.LintRun, DRagLint.V169.Sonar4, DRagLint.V210.SecretFiles</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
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
    /// <summary>Scans the files one by one; a file that cannot be read costs its own findings only (2.12).</summary>
    /// <param name="AFiles">The files.</param>
    /// <param name="AScan">The findings of one file, e.g. ScanConfigFile.</param>
    /// <returns>All findings, in the order of the files.</returns>
    /// <exception cref="ESettingsUnreadable">A settings file of the run is unreadable.</exception>
    class function ScanEach(const AFiles: TArray<string>; const AScan: TFileScan): TArray<TLintFinding>; static;
    /// <summary>True for a configuration file or .sql script: lint-all reads those in the folders of the sources, and no
    /// project file names them.</summary>
    /// <param name="APath">Any path; only the name and extension are looked at.</param>
    /// <returns>IsConfigFile, or the extension .sql.</returns>
    class function IsFileBesideSources(const APath: string): Boolean; static;
    /// <summary>Whether a file that no project file names belongs to the project, by its place.</summary>
    /// <param name="AFile">The configuration file or script.</param>
    /// <param name="AProjectPath">The .dproj / .dpr / .dpk of the run.</param>
    /// <returns>True when the file lies in the folder of the project file or below it, no folder between holds a project
    /// file of its own, and the file is not named after another project in the project's folder (Other.dproj, Other.ini).</returns>
    /// <remarks>Reads folder listings, no file contents.</remarks>
    class function LiesInProjectFolder(const AFile, AProjectPath: string): Boolean; static;
    /// <summary>G-71: the commands the project sends and the counterpart never handles.</summary>
    /// <param name="AStore">The project index; must be a SQLite store.</param>
    /// <param name="ACounterpart">The counterpart project's index; must be a SQLite store.</param>
    /// <returns>One finding per command at its first send site; nil when either store is nil or not SQLite.</returns>
    class function SentNotHandled(const AStore, ACounterpart: ISymbolStore): TArray<TLintFinding>; static;
  end;

  /// <summary>Checker entry points of v169 lane SONAR-4; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. No per-file, form or raw-bytes hook: the dispatch row passes NoFileCheck /
  /// NoBytesCheck (a .pas literal is secret-literal-value's).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV169Sonar4Rules = class
  public
    /// <summary>Declares secret-in-config-file (security) and sent-not-handled (project-wide), both warning, ON.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up; must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V169.Sonar4.TV169Sonar4Rules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Project-wide: the config files beside the sources, and sent-not-handled when the run has a counterpart.</summary>
    /// <param name="ACtx">The project; CounterpartStore nil = sent-not-handled is silent.</param>
    /// <returns>Findings of both rules this run reports; nil when none.</returns>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  DRagLint.Core.Encoding, { TSourceFile }
  System.SysUtils
  , System.IOUtils
  , System.StrUtils
  , System.Generics.Defaults
  , DRagLint.Storage.SQLite
  , DRagLint.Storage.ProtocolCommands
  , DRagLint.V165.Sonar2
  ;

const
  SEV_WARNING = 'warning';
  CONFIG_EXTENSIONS: array[0..8] of string = ('.ini', '.json', '.dproj', '.env', '.cfg', '.config', '.properties',
    '.yaml', '.yml');
  MAX_CONFIG_BYTES = 1024 * 1024;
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
  var LSize: Int64:= TFile.GetSize(AFile);
  if (LSize = 0) or (LSize > MAX_CONFIG_BYTES) then { empty: also the file this run's own output is redirected to }
    Exit;
  var LBytes: TBytes:= TSourceFile.ReadAllBytes(AFile);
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

class function TSonar4Checks.ScanEach(const AFiles: TArray<string>; const AScan: TFileScan): TArray<TLintFinding>;
begin
  Result:= nil;
  for var F: string in AFiles do
    try
      Result:= Result + AScan(F);
    except
      on ESettingsUnreadable do raise; { ends the run }
      on ESourceUnreadable do ;  // dl:ok empty-on-handler@b304 -- REVIEWED 2026-12-28: the shared reader has named the file and set the exit code
    end;
end;

class function TSonar4Checks.IsFileBesideSources(const APath: string): Boolean;
begin
  Result:= IsConfigFile(APath) or SameText(ExtractFileExt(APath), '.sql');
end;

{ The names of the project files directly in a folder, without the extension. }
function ProjectsIn(const ADir: string): TArray<string>;
begin
  Result:= nil;
  for var F: string in TDirectory.GetFiles(ADir) do
    if MatchText(ExtractFileExt(F), ['.dproj', '.dpr', '.dpk']) then
      Result:= Result + [TPath.GetFileNameWithoutExtension(F)];
end;

class function TSonar4Checks.LiesInProjectFolder(const AFile, AProjectPath: string): Boolean;
begin
  var LOwn: string:= TPath.GetFileNameWithoutExtension(AProjectPath);
  var LRoot: string:= ExtractFileDir(TPath.GetFullPath(AProjectPath));
  var LDir: string:= ExtractFileDir(TPath.GetFullPath(AFile));
  if not StartsText(IncludeTrailingPathDelimiter(LRoot), IncludeTrailingPathDelimiter(LDir)) then
    Exit(False);
  if SameText(LDir, LRoot) then
  begin
    for var LName: string in ProjectsIn(LRoot) do
      if not SameText(LName, LOwn) and StartsText(LName + '.', ExtractFileName(AFile)) then
        Exit(False);
    Exit(True);
  end;
  while not SameText(LDir, LRoot) do
  begin
    if Length(ProjectsIn(LDir)) > 0 then
      Exit(False);
    LDir:= ExtractFileDir(LDir);
  end;
  Result:= True;
end;
class function TSonar4Checks.SentNotHandled(const AStore, ACounterpart: ISymbolStore): TArray<TLintFinding>;
begin
  Result:= nil;
  if (AStore = nil) or (ACounterpart = nil) or (AStore is not TSQLiteSymbolStore) or
     (ACounterpart is not TSQLiteSymbolStore) then
    Exit;
  for var C: TSentCommand in SentCommands(AStore as TSQLiteSymbolStore, ACounterpart as TSQLiteSymbolStore) do
  begin
    if C.Handled then
      Continue;
    var F: TLintFinding:= Default(TLintFinding);
    F.RuleId:= RULE_SENT_NOT_HANDLED;
    F.Severity:= SEV_WARNING;
    F.SymbolName:= C.Name;
    F.FilePath:= C.Path;
    F.StartLine:= C.Line;
    F.StartCol:= C.Col;
    F.EndLine:= F.StartLine;
    F.EndCol:= F.StartCol + Length(F.SymbolName);
    F.Message:= Format('Protocol command %s is sent here (%d sending routine(s)) but the counterpart index never ' +
      'handles it: the other side has no handler, or the command is dead', [C.Name, C.Senders]);
    Result:= Result + [F];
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
    Result:= TSonar4Checks.ScanEach(TSonar4Checks.ConfigFilesBeside(ACtx.FilePaths, ACtx.ProjectPath), TSonar4Checks.ScanConfigFile);
  if (ACtx.CounterpartStore <> nil) and ACtx.Wants(RULE_SENT_NOT_HANDLED) then
    Result:= Result + TSonar4Checks.SentNotHandled(ACtx.Store, ACtx.CounterpartStore);
end;

end.
