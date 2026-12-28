unit DRagLint.CLI.StaleReindex;

/// <summary>2.4 STALEREIDX24 (owner ruling, RAWBYTESAV24 Q1): before lint / lint-all reads a PROJECT index whose
/// indexed files changed on disk, or whose last index run did not finish, an incremental `index --project` refreshes it, so the run lints the code as it is
/// and not as it was. `--no-reindex` opts out (frozen copies, measurements) and keeps the 2.3 behaviour. A refresh is
/// announced on stderr before it starts and says how far it is (2.8), because it takes minutes when another engine version built the
/// index; such a full read has no time limit unless --reindex-limit gives one. An index run that was stopped is finished first, too (2.8):
/// its files on disk may look unchanged while half of the index is old. Either way one
/// stderr line `drag-lint: notice: stale-index -- ...` says what happened, and a --json run carries the same fact as a
/// note row (rule "stale-index"; a notice, never a finding: no --fail-on, no baseline, no exit code).</summary>
/// <remarks>Only a project index (scan_type project) whose project file is known (--project, or the one project
/// source the index holds) and whose file can be written is refreshed; a library or folder index, an unknown project
/// or a read-only file is only reported. The refresh is a CHILD engine (DRagLint.CLI.Common.RefreshProjectIndex), so
/// its progress never reaches this run's stdout. The MCP server and the LSP lint in-process and never come here:
/// they only report. Not thread-safe: one CLI run at a time, like the rest of the CLI's run state.</remarks>

interface

uses
  System.JSON,
  DRagLint.CLI.Common,
  DRagLint.Core.Notices; // dl:unit DRagLint.Core.Notices accepted

const
  /// <summary>Rule id of the stale-index note row and of the stderr notice.</summary>
  STALE_INDEX_NOTICE = NOTICE_STALE_INDEX;

type
  /// <summary>One lint verb run (DoLintAttributed, RunLintAll).</summary>
  TStaleLintRun = reference to function(const pArgs: TArgs): Integer;

/// <summary>Runs one lint verb, refreshing a stale project index first unless --no-reindex.</summary>
/// <param name="pArgs">The verb's arguments: DbPath (else, with --project, the manifest's project index), ProjectPath,
/// NoReindex, ReindexLimit, Fix, LibraryDbs.</param>
/// <param name="pVerb">'lint' or 'lint-all'; named in a failure line.</param>
/// <param name="pRun">The verb itself.</param>
/// <returns>pRun's exit code; the refresh never changes it. 2 when --reindex-limit is no whole number of seconds.</returns>
/// <remarks>A --fix run is not refreshed (its paths handle a stale file themselves). A failed child index is reported
/// and the run lints the index as it is. The outcome is visible to StaleIndexNoteRows until pRun returns.</remarks>
function RunWithStaleReindex(const pArgs: TArgs; const pVerb: string; const pRun: TStaleLintRun): Integer;

/// <summary>The note rows of the current run's stale-index outcome, for the --json findings document.</summary>
/// <returns>One new row when the index was stale (the caller owns it), else an empty array.</returns>
function StaleIndexNoteRows: TArray<TJSONObject>;

/// <summary>2.5 STALEDBNOTICE25: records that some indexed files are gone from disk, for this run's notice.</summary>
/// <param name="pMissing">Indexed, in-scope source files that no longer exist.</param>
/// <param name="pTotal">Indexed, in-scope source files (existing or not).</param>
/// <param name="pExample">One missing path.</param>
/// <param name="pDb">The index the files came from.</param>
procedure NoteMissingIndexedFiles(pMissing, pTotal: Integer; const pExample, pDb: string);

/// <summary>The stderr notice of the recorded missing files.</summary>
/// <returns>'drag-lint: notice: missing-indexed-files -- N of M indexed file(s) are missing on disk (e.g. P); they were
/// not linted -- reindex or point --db at the right tree', or '' when none was recorded.</returns>
function MissingIndexedNoticeLine: string;

/// <summary>The notice row (rule missing-indexed-files, kind notice once marked) of the recorded missing files.</summary>
/// <returns>One new row (the caller owns it), or an empty array when none was recorded.</returns>
function MissingIndexedNoteRows: TArray<TJSONObject>;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.IOUtils,
  DRagLint.Core.IndexRunState, // dl:unit DRagLint.Core.IndexRunState accepted -- the schema_meta key travels with the parser and the wording of its value
  DRagLint.Core.Interfaces,
  DRagLint.Core.Model,  // dl:unit DRagLint.Core.Model accepted -- the extractor version is declared once
  DRagLint.Core.Versions, // dl:unit DRagLint.Core.Versions accepted -- the key of the stamp travels with the version compare
  DRagLint.Storage.SQLite,
  DRagLint.Index.Freshness,
  DRagLint.CLI.ConfigAnchor,
  DRagLint.CLI.ReindexProgress,
  DRagLint.CLI.RenewHint,
  DRagLint.CLI.ConsumerDbs;

type
  /// <summary>What the pre-lint freshness step found and did for one run.</summary>
  TStaleReindexOutcome = record
    /// <summary>True when the project index had indexed files changed on disk at the start of the run, or an unfinished index run.</summary>
    Stale    : Boolean;
    /// <summary>True when the child incremental index exited 0.</summary>
    Reindexed: Boolean;
    /// <summary>The project index.</summary>
    Db       : string;
    /// <summary>The project file the refresh used ('' when none is known).</summary>
    Project  : string;
    /// <summary>The options the index was built with, as the refresh repeats them; '' = none were typed.</summary>
    BuildArgs: string;
    /// <summary>The run named no library and the one the index was resolved with is gone: what to say; else ''.</summary>
    LibraryGone: string;
    /// <summary>Indexed files whose mtime differed.</summary>
    Changed  : Integer;
    /// <summary>Indexed files compared.</summary>
    Checked  : Integer;
    /// <summary>Why the index was NOT refreshed ('--no-reindex', 'the index file is read-only', ...); '' when it was.</summary>
    Reason   : string;
    /// <summary>The older extractor version that built the index: the refresh reads every file again then. '' = the changed files only.</summary>
    OldEngine: string;
    /// <summary>What an index run that did not finish left, in words; '' = the last run finished, or one is writing the index now.</summary>
    Unfinished: string;
    /// <summary>Wall time of the child index, ms.</summary>
    Ms       : Int64;
  end;

const
  EXIT_USAGE = 2;
  EXTRACTOR_LIMB = 'v='; { the first limb of the indexer stamp }

var
  { The outcome of the lint run in progress; Default = nothing to say. }
  GOutcome: TStaleReindexOutcome;
  { Indexed files gone from disk in the lint-all run in progress; GMissing = 0 = nothing to say. }
  GMissing: Integer;
  GMissingTotal: Integer;
  GMissingExample: string;
  GMissingDb: string;

{ What every stderr line of an outcome starts with. }
function NoticeHead(const pOutcome: TStaleReindexOutcome): string;
begin
  if pOutcome.Unfinished <> '' then Exit(Format('drag-lint: notice: %s -- %s; ', [STALE_INDEX_NOTICE, pOutcome.Unfinished]));
  Result:= Format('drag-lint: notice: %s -- %d of %d indexed file(s) had changed since the index was built; ',
    [STALE_INDEX_NOTICE, pOutcome.Changed, pOutcome.Checked]);
end;

{ The --reindex-limit of the run in seconds, REINDEX_LIMIT_NONE for 0. Without the flag a refresh that may read every file has no limit
  and any other one the default. False: the value is no whole number of seconds. }
function TryReindexLimit(const pText: string; const pOutcome: TStaleReindexOutcome; out pLimitS: Integer): Boolean;
begin
  pLimitS:= if (pOutcome.OldEngine <> '') or (pOutcome.Unfinished <> '') then REINDEX_LIMIT_NONE else REINDEX_LIMIT_DEFAULT;
  if pText = '' then Exit(True);
  Result:= TryStrToInt(pText, pLimitS) and (pLimitS >= 0);
  if pLimitS = 0 then pLimitS:= REINDEX_LIMIT_NONE;
end;

{ The line before the refresh: what starts now, why it may take long, how long it may take and how to skip it. }
function RefreshStartsLine(const pOutcome: TStaleReindexOutcome; pLimitS: Integer): string;
begin
  Result:= NoticeHead(pOutcome) + Format('reindexing now, before linting (index --project "%s" --db "%s"%s). ', [pOutcome.Project, pOutcome.Db, pOutcome.BuildArgs]);
  if pOutcome.OldEngine <> '' then
    Result:= Result + Format('Extractor %s built this index and this engine has %s, so every file is read again: this can take minutes. ',
      [pOutcome.OldEngine, DRAGLINT_EXTRACTOR_VERSION]);
  if (pOutcome.OldEngine <> '') or (pOutcome.Unfinished <> '') then
    Result:= Result + (if pLimitS = REINDEX_LIMIT_NONE then 'There is no time limit; ' else Format('It ends after %d s (--reindex-limit); ', [pLimitS])) +
      'what is read stays when it is stopped, and the next run goes on with the rest. To do it once without lint, run the index command above. ';
  Result:= Result + '--no-reindex lints the index as it is.';
end;

{ The stderr notice of an outcome: '' when it is not stale. }
function StaleIndexNoticeLine(const pOutcome: TStaleReindexOutcome): string;
begin
  if not pOutcome.Stale then Exit('');
  Result:= NoticeHead(pOutcome);
  if pOutcome.Reindexed then
    Result:= Result + (if pOutcome.OldEngine <> '' then 'reindexed completely' else if pOutcome.Unfinished <> '' then 'that run was finished' else 'reindexed incrementally') + Format(' before linting (index --project "%s" --db "%s"%s, %d ms). ' +
      '--no-reindex lints the index as it is.', [pOutcome.Project, pOutcome.Db, pOutcome.BuildArgs, pOutcome.Ms])
  else
    Result:= Result + Format('NOT reindexed (%s): findings may describe the code as it was.', [pOutcome.Reason]);
end;

{ The project index this run reads: --db, else (with --project) the first project index the manifest selects. }
function ProjectIndexOf(const pArgs: TArgs): string;
begin
  Result:= pArgs.DbPath;
  if (Result <> '') or (pArgs.ProjectPath = '') then Exit;
  var LibDb: string;
  SplitConsumerDbs(pArgs, ResolveConsumerDbs(pArgs), Result, LibDb);
end;

{ True when pDb can be opened for writing; else pWhy says why. Opens and closes the file once, writing nothing. }
function IndexWritable(const pDb: string; out pWhy: string): Boolean;
begin
  pWhy:= '';
  {$WARN SYMBOL_PLATFORM OFF} { the engine is Windows-only; the read-only attribute is what a frozen copy carries }
  var Attr: Integer:= FileGetAttr(pDb);
  if (Attr <> faInvalid) and ((Attr and faReadOnly) <> 0) then { a file that is gone meanwhile has every bit set }
  {$WARN SYMBOL_PLATFORM ON}
  begin
    pWhy:= 'the index file is read-only';
    Exit(False);
  end;
  try
    TFileStream.Create(pDb, fmOpenReadWrite or fmShareDenyNone).Free;
    Result:= True;
  except
    on E: EFOpenError do
    begin
      pWhy:= 'the index file cannot be opened for writing: ' + E.Message;
      Result:= False;
    end;
  end;
end;

{ The freshness of a project index, or Stale = False for any other index (or one that cannot be read), with the project
  file of a refresh: a --project that exists, else the one project source the index holds. Opened without the
  freshness notes of OpenReadOnlyStore (they would advise a refresh this step is about to make). The store is released
  before return, so a child index never meets this run's read handle. }
function ProbeProjectIndex(const pDb, pProject: string; const pLibraryDbs: TArray<string>): TStaleReindexOutcome;
begin
  Result:= Default(TStaleReindexOutcome);
  Result.Db:= pDb;
  if (pDb = '') or not TFile.Exists(pDb) then Exit;
  var Why: string;
  var Store: ISymbolStore:= TSQLiteSymbolStore.OpenReadable(pDb, Why);
  if not Assigned(Store) then Exit;
  if not SameText(Store.GetMetaValue(SCAN_TYPE_KEY), SCAN_TYPE_PROJECT) then Exit;
  var Rep: TFreshnessReport:= ProbeIndexFreshness(Store, 1);
  if not IndexRunIsLive(pDb) then Result.Unfinished:= IndexRunReason(ParseIndexRunMarks(Store.GetMetaValue(INDEX_RUN_STATE_META_KEY)));
  Result.Stale  := (Rep.Verdict = fvStale) or (Result.Unfinished <> '');
  Result.Changed:= Rep.Changed;
  Result.Checked:= Rep.Checked;
  var BuiltBy: string:= FingerprintVersionLimb(Store.GetMetaValue(INDEXER_FINGERPRINT_META_KEY), EXTRACTOR_LIMB);
  if (BuiltBy <> '') and (CompareDottedVersions(BuiltBy, DRAGLINT_EXTRACTOR_VERSION) < 0) then Result.OldEngine:= BuiltBy;
  if not Result.Stale then Exit;
  Result.BuildArgs:= StoredBuildArgs(Store, not NamesLibrary(pLibraryDbs));
  if pLibraryDbs = nil then Result.LibraryGone:= LibraryGone(Store);
  Result.Project:= if TFile.Exists(pProject) then pProject else BuiltFromProject(Store, ProjectFileOfStore(Store));
end;

{ Runs the child index within pLimitS and prints how far it is; fills Reindexed, Ms and, when it failed, Reason. }
procedure RunRefresh(const pArgs: TArgs; const pVerb: string; pLimitS: Integer; var pOutcome: TStaleReindexOutcome);
begin
  Writeln(ErrOutput, RefreshStartsLine(pOutcome, pLimitS));
  Flush(ErrOutput); { a redirected stderr is written at the end of the run otherwise }
  var Rx: TUsesReindex:= Default(TUsesReindex);
  Rx.Project   := pOutcome.Project;
  Rx.Db        := pOutcome.Db;
  Rx.LibraryDbs:= pArgs.LibraryDbs;
  Rx.LimitS    := pLimitS;
  var Db: string:= pOutcome.Db;
  Rx.OnBeat:= procedure(pSeconds: Int64)
    begin
      Writeln(ErrOutput, ReindexProgressLine(pVerb, Db, pSeconds));
      Flush(ErrOutput);
    end;
  RefreshProjectIndex(Rx);
  pOutcome.Ms:= Rx.Ms;
  pOutcome.Reindexed:= Rx.Status = 'done';
  if pOutcome.Reindexed then Exit;
  Writeln(ErrOutput, 'drag-lint: ' + pVerb + ': reindex failed -- ' + Rx.Reason);
  pOutcome.Reason:= 'the incremental index failed, see the line above';
  if Rx.TimedOut and (Rx.Remains <> '') then
    pOutcome.Reason:= Format('stopped after %d s: %s; the next run goes on with the rest', [Rx.Ms div MSecsPerSec, Rx.Remains]);
end;

{ Decides and, when it may, refreshes; prints the notice. }
function RefreshStaleIndex(const pArgs: TArgs; const pVerb: string): TStaleReindexOutcome;
begin
  Result:= ProbeProjectIndex(ProjectIndexOf(pArgs), pArgs.ProjectPath, pArgs.LibraryDbs);
  if not Result.Stale then Exit;
  var LimitS: Integer;
  TryReindexLimit(pArgs.ReindexLimit, Result, LimitS); { RunWithStaleReindex refused a bad one }
  var Why: string;
  if pArgs.NoReindex then
    Result.Reason:= '--no-reindex'
  else if Result.Project = '' then
    Result.Reason:= 'no project file is known for this index; pass --project <file.dproj>'
  else if Result.LibraryGone <> '' then
    Result.Reason:= Result.LibraryGone
  else if IndexWritable(Result.Db, Why) then
    RunRefresh(pArgs, pVerb, LimitS, Result)
  else
    Result.Reason:= Why;
  Writeln(ErrOutput, StaleIndexNoticeLine(Result));
end;

function RunWithStaleReindex(const pArgs: TArgs; const pVerb: string; const pRun: TStaleLintRun): Integer;
begin
  GOutcome:= Default(TStaleReindexOutcome);
  var LimitS: Integer;
  if not TryReindexLimit(pArgs.ReindexLimit, GOutcome, LimitS) then
  begin
    Writeln(ErrOutput, Format('ERROR: --reindex-limit takes a whole number of seconds (0 = no limit), not "%s"', [pArgs.ReindexLimit]));
    Exit(EXIT_USAGE);
  end;
  if not pArgs.Fix then
    GOutcome:= RefreshStaleIndex(pArgs, pVerb);
  try
    Result:= pRun(pArgs);
  finally
    GOutcome:= Default(TStaleReindexOutcome);
    GMissing:= 0;
  end;
end;

procedure NoteMissingIndexedFiles(pMissing, pTotal: Integer; const pExample, pDb: string);
begin
  GMissing:= pMissing;
  GMissingTotal:= pTotal;
  GMissingExample:= pExample;
  GMissingDb:= pDb;
end;

function MissingIndexedNoticeLine: string;
begin
  if GMissing = 0 then Exit('');
  Result:= Format('drag-lint: notice: %s -- %d of %d indexed file(s) are missing on disk (e.g. %s); they were not linted -- reindex or point --db at the right tree',
    [NOTICE_MISSING_INDEXED_FILES, GMissing, GMissingTotal, GMissingExample]);
end;

function MissingIndexedNoteRows: TArray<TJSONObject>;
begin
  Result:= nil;
  if GMissing = 0 then Exit;
  var Row: TJSONObject:= TJSONObject.Create;
  Row.AddPair('rule', NOTICE_MISSING_INDEXED_FILES);
  Row.AddPair('severity', 'info');
  Row.AddPair('file_path', GMissingDb);
  for var Key: string in TArray<string>.Create('start_line', 'start_col', 'end_line', 'end_col') do Row.AddPair(Key, TJSONNumber.Create(0));
  Row.AddPair('message', MissingIndexedNoticeLine.Substring(Length('drag-lint: notice: ')));
  Row.AddPair('missing', TJSONNumber.Create(GMissing));
  Row.AddPair('indexed', TJSONNumber.Create(GMissingTotal));
  Row.AddPair('example', GMissingExample);
  Result:= [Row];
end;

function StaleIndexNoteRows: TArray<TJSONObject>;
begin
  Result:= nil;
  if not GOutcome.Stale then Exit;
  var Row: TJSONObject:= TJSONObject.Create;
  Row.AddPair('rule', STALE_INDEX_NOTICE);
  Row.AddPair('severity', 'info');
  Row.AddPair('file_path', GOutcome.Db);
  for var Key: string in TArray<string>.Create('start_line', 'start_col', 'end_line', 'end_col') do
    Row.AddPair(Key, TJSONNumber.Create(0));
  Row.AddPair('message', StaleIndexNoticeLine(GOutcome).Substring(Length('drag-lint: notice: ')));
  Row.AddPair('reindexed', TJSONBool.Create(GOutcome.Reindexed));
  Row.AddPair('changed', TJSONNumber.Create(GOutcome.Changed));
  Row.AddPair('checked', TJSONNumber.Create(GOutcome.Checked));
  Row.AddPair('project', GOutcome.Project);
  Row.AddPair('reason', GOutcome.Reason);
  Row.AddPair('reindex_ms', TJSONNumber.Create(GOutcome.Ms));
  Result:= [Row];
end;

end.
