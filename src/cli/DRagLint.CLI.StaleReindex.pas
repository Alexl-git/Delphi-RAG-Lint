unit DRagLint.CLI.StaleReindex;

/// <summary>2.4 STALEREIDX24 (owner ruling, RAWBYTESAV24 Q1): before lint / lint-all reads a PROJECT index whose
/// indexed files changed on disk, an incremental `index --project` refreshes it, so the run lints the code as it is
/// and not as it was. `--no-reindex` opts out (frozen copies, measurements) and keeps the 2.3 behaviour. Either way one
/// stderr line `drag-lint: notice: stale-index -- ...` says what happened, and a --json run carries the same fact as a
/// note row (rule "stale-index"; a notice, never a finding: no --fail-on, no baseline, no exit code).</summary>
/// <remarks>Only a project index (scan_type project) whose project file is known (--project, or the one project
/// source the index holds) and whose file can be written is refreshed; a library or folder index, an unknown project
/// or a read-only file is only reported. The refresh is a CHILD engine (DRagLint.CLI.Common.ReindexOwnerProject), so
/// its progress never reaches this run's stdout. The MCP server and the LSP lint in-process and never come here:
/// they only report. Not thread-safe: one CLI run at a time, like the rest of the CLI's run state.</remarks>

interface

uses
  System.SysUtils,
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
/// NoReindex, Fix, LibraryDbs.</param>
/// <param name="pVerb">'lint' or 'lint-all'; named in a failure line.</param>
/// <param name="pRun">The verb itself.</param>
/// <returns>pRun's exit code, which the refresh never changes; 2 instead of 0 when SkipUnreadable skipped a file
/// (2.6 LOCKENABLE26: a run that did not read every file never reports clean).</returns>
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

/// <summary>2.6 LOCKENABLE26: can this source file be opened for reading? When it cannot (another process holds it,
/// no access), records it for this run and writes one stderr line 'drag-lint: notice: unreadable-files -- SKIP P: ...'.</summary>
/// <param name="pPath">An existing file that the run is about to lint.</param>
/// <returns>True when the file must be skipped.</returns>
/// <remarks>A probe: a lock taken after it is not covered.</remarks>
function SkipUnreadable(const pPath: string): Boolean;

/// <summary>The end of the lint-all summary line for the skipped files.</summary>
/// <returns>' -- N file(s) not read (named on stderr)', or '' when none was skipped.</returns>
function UnreadableSummarySuffix: string;

/// <summary>One notice row (rule unreadable-files) per skipped file, for the notices file / --notices-in-findings.</summary>
/// <returns>New rows (the caller owns them); empty when none was skipped.</returns>
function UnreadableNoteRows: TArray<TJSONObject>;

implementation

uses
  System.Classes,
  System.Generics.Collections,
  System.IOUtils,
  DRagLint.Core.Interfaces,
  DRagLint.Storage.SQLite,
  DRagLint.Index.Freshness,
  DRagLint.Core.Encoding, // dl:ok global-only-uses-edge@b0d0, uses-global-census@b0d0 -- REVIEWED 2026-12-24 LOCKENABLE26: the hook is this run's only tie to the source readers
  DRagLint.CLI.ConfigAnchor,
  DRagLint.CLI.ConsumerDbs;

{ Records one skipped file and names it on stderr, once per run. }
procedure NoteUnreadable(const pPath, pReason: string); forward;

type
  /// <summary>What the pre-lint freshness step found and did for one run.</summary>
  TStaleReindexOutcome = record
    /// <summary>True when the project index had indexed files changed on disk at the start of the run.</summary>
    Stale    : Boolean;
    /// <summary>True when the child incremental index exited 0.</summary>
    Reindexed: Boolean;
    /// <summary>The project index.</summary>
    Db       : string;
    /// <summary>The project file the refresh used ('' when none is known).</summary>
    Project  : string;
    /// <summary>Indexed files whose mtime differed.</summary>
    Changed  : Integer;
    /// <summary>Indexed files compared.</summary>
    Checked  : Integer;
    /// <summary>Why the index was NOT refreshed ('--no-reindex', 'the index file is read-only', ...); '' when it was.</summary>
    Reason   : string;
    /// <summary>Wall time of the child index, ms.</summary>
    Ms       : Int64;
  end;

var
  { The outcome of the lint run in progress; Default = nothing to say. }
  GOutcome: TStaleReindexOutcome;
  { Indexed files gone from disk in the lint-all run in progress; GMissing = 0 = nothing to say. }
  GMissing: Integer;
  GMissingTotal: Integer;
  GMissingExample: string;
  GMissingDb: string;
  GUnreadable: TArray<TPair<string, string>>; // path, message

{ The stderr notice of an outcome: '' when it is not stale. }
function StaleIndexNoticeLine(const pOutcome: TStaleReindexOutcome): string;
begin
  if not pOutcome.Stale then Exit('');
  Result:= Format('drag-lint: notice: %s -- %d of %d indexed file(s) had changed since the index was built; ',
    [STALE_INDEX_NOTICE, pOutcome.Changed, pOutcome.Checked]);
  if pOutcome.Reindexed then
  begin
    Result:= Result + Format('reindexed incrementally before linting (index --project "%s" --db "%s", %d ms). ' +
      '--no-reindex lints the index as it is.', [pOutcome.Project, pOutcome.Db, pOutcome.Ms]);
  end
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
  if (FileGetAttr(pDb) and faReadOnly) <> 0 then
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
function ProbeProjectIndex(const pDb, pProject: string): TStaleReindexOutcome;
begin
  Result:= Default(TStaleReindexOutcome);
  Result.Db:= pDb;
  if (pDb = '') or not TFile.Exists(pDb) then Exit;
  var Why: string;
  var Store: ISymbolStore:= TSQLiteSymbolStore.OpenReadable(pDb, Why);
  if not Assigned(Store) then Exit;
  if not SameText(Store.GetMetaValue(SCAN_TYPE_KEY), SCAN_TYPE_PROJECT) then Exit;
  var Rep: TFreshnessReport:= ProbeIndexFreshness(Store, 1);
  Result.Stale  := Rep.Verdict = fvStale;
  Result.Changed:= Rep.Changed;
  Result.Checked:= Rep.Checked;
  if Result.Stale then
    Result.Project:= if TFile.Exists(pProject) then pProject else ProjectFileOfStore(Store);
end;

{ Decides and, when it may, refreshes; prints the notice. }
function RefreshStaleIndex(const pArgs: TArgs; const pVerb: string): TStaleReindexOutcome;
begin
  Result:= ProbeProjectIndex(ProjectIndexOf(pArgs), pArgs.ProjectPath);
  if not Result.Stale then Exit;
  var Why: string;
  if pArgs.NoReindex then
    Result.Reason:= '--no-reindex'
  else if Result.Project = '' then
    Result.Reason:= 'no project file is known for this index; pass --project <file.dproj>'
  else if IndexWritable(Result.Db, Why) then
  begin
    var Started: UInt64:= TThread.GetTickCount64;
    Result.Reindexed:= ReindexOwnerProject(Result.Project, Result.Db, pVerb, pArgs.LibraryDbs);
    Result.Ms:= TThread.GetTickCount64 - Started;
    if not Result.Reindexed then
      Result.Reason:= 'the incremental index failed, see the line above';
  end
  else
  begin
    Result.Reason:= Why;
  end;
  Writeln(ErrOutput, StaleIndexNoticeLine(Result));
end;

function RunWithStaleReindex(const pArgs: TArgs; const pVerb: string; const pRun: TStaleLintRun): Integer;
begin
  GOutcome:= Default(TStaleReindexOutcome);
  if not pArgs.Fix then
    GOutcome:= RefreshStaleIndex(pArgs, pVerb);
  OnUnreadableSource:= procedure(pPath, pReason: string) begin NoteUnreadable(pPath, pReason); end;
  try
    Result:= pRun(pArgs);
    if (Result = 0) and (Length(GUnreadable) > 0) then
    begin
      Result:= 2;
    end;
  finally
    GOutcome:= Default(TStaleReindexOutcome);
    GMissing:= 0;
    GUnreadable:= nil;
    OnUnreadableSource:= nil;
  end;
end;

{ Records one skipped file and names it on stderr, once per run. }
procedure NoteUnreadable(const pPath, pReason: string);
begin
  for var Skip: TPair<string, string> in GUnreadable do
  begin
    if SameText(Skip.Key, pPath) then
    begin
      Exit;
    end;
  end;
  var Line: string:= Format('SKIP %s: %s -- not linted', [pPath, pReason.Replace(#13, ' ').Replace(#10, ' ')]);
  GUnreadable:= GUnreadable + [TPair<string, string>.Create(pPath, Line)];
  Writeln(ErrOutput, Format('drag-lint: notice: %s -- %s', [NOTICE_UNREADABLE_FILES, Line]));
end;

function SkipUnreadable(const pPath: string): Boolean;
begin
  try
    TFileStream.Create(pPath, fmOpenRead or fmShareDenyNone).Free;
    Result:= False;
  except
    on E: EStreamError do
    begin
      NoteUnreadable(pPath, E.Message);
      Result:= True;
    end;
  end;
end;

function UnreadableSummarySuffix: string;
begin
  Result:= if Length(GUnreadable) = 0 then '' else Format(' -- %d file(s) not read (named on stderr)', [Length(GUnreadable)]);
end;

function UnreadableNoteRows: TArray<TJSONObject>;
begin
  Result:= nil;
  for var Skip: TPair<string, string> in GUnreadable do
  begin
    var Row: TJSONObject:= TJSONObject.Create; // dl:ok object-leak@8226 -- REVIEWED 2026-12-24 LOCKENABLE26: returned to the caller, which owns it
    Row.AddPair('rule', NOTICE_UNREADABLE_FILES);
    Row.AddPair('severity', 'warning');
    Row.AddPair('file_path', Skip.Key);
    for var Key: string in TArray<string>.Create('start_line', 'start_col', 'end_line', 'end_col') do Row.AddPair(Key, TJSONNumber.Create(0));
    Row.AddPair('message', Skip.Value);
    Result:= Result + [Row];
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
  var Row: TJSONObject:= TJSONObject.Create; // dl:ok object-leak@8226 -- REVIEWED 2026-12-23 STALEDBNOTICE25: returned to the caller, which owns it (the notice list it is added to frees it)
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
  var Row: TJSONObject:= TJSONObject.Create; // dl:ok object-leak@8226 -- REVIEWED 2026-12-22 STALEREIDX24: returned to the caller, which owns it (the JSON array it is added to frees it)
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
