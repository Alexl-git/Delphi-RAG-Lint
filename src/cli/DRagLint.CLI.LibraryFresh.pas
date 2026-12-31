unit DRagLint.CLI.LibraryFresh;

{ 1.68 LIBFRESH -- `index --all --fresh`: rebuild every platform library from scratch.

  Owner 2026-12-08: "a command to rebuild from scratch ... rebuild all libraries in parallel".
  A from-scratch build skips the per-file delete of old rows: the 1.67 deploy built Win32
  (6966 files) and Win64 (7162 files) side by side in ~1 h 50-55 min, against ~2.5 h EACH in
  place. This unit is the orchestrator that replaces the manual recipe (move the DB aside,
  run `index --all --only Library --platform <p>`) and tools\reparse-libraries.ps1 -Fresh:

    * one child engine per platform library (`index --all --only <Section> --platform <p>
      --fresh-into <db>.fresh --jobs 1`), all at once unless --sequential or free RAM says no;
    * each child builds a NEW file, <db>.fresh, next to the live one -- the live library keeps
      answering the whole time, and a killed or failed child leaves it untouched;
    * on a child's success the swap moves <db> to <db>.before-fresh and <db>.fresh to <db>
      (-wal / -shm travel with their file); a swap that fails half-way moves the old DB back,
      so a platform is never left without a library;
    * a re-run resumes a part-built <db>.fresh file per file, like any index run. }

interface

uses
  DRagLint.CLI.Common,
  DRagLint.Index.Plan;

const
  /// <summary>Suffix of the file a fresh build writes: <c>&lt;db&gt;.fresh</c>.</summary>
  FRESH_NEW_SUFFIX = '.fresh';
  /// <summary>Suffix the replaced library is kept under: <c>&lt;db&gt;.before-fresh</c>.</summary>
  FRESH_ASIDE_SUFFIX = '.before-fresh';
  /// <summary>Suffix of one platform's child log: <c>&lt;db&gt;.fresh.log</c>.</summary>
  FRESH_LOG_SUFFIX = '.fresh.log';
  /// <summary>Working set budgeted per child, in MB. Measured on the 1.67 deploy: two library
  /// children together peaked at ~5.5 GB, ~2.75 GB each, rounded up.
  /// Override: environment DRAGLINT_FRESH_MB_PER_JOB.</summary>
  FRESH_MB_PER_JOB = 3072;
  /// <summary>Size assumed for a library with no old DB to measure, in MB (the 1.67 libraries
  /// are 3.3-3.5 GB).</summary>
  FRESH_DEFAULT_DB_MB = 4096;
  /// <summary>Disk headroom over the old DB size, in percent: a new build may grow and writes a
  /// WAL while it runs.</summary>
  FRESH_DISK_HEADROOM_PCT = 25;
  /// <summary>Default seconds between progress lines.</summary>
  FRESH_PROGRESS_SEC = 60;

type
  /// <summary>One platform library of a fresh rebuild: where it lives, where it is built, and
  /// what the preflight measured.</summary>
  TFreshLibrary = record
    Section : string ; // manifest section name, e.g. Library
    Platform: string ;
    LiveDb  : string ; // the library DB every engine reads
    NewDb   : string ; // <LiveDb>.fresh -- built by the child
    AsideDb : string ; // <LiveDb>.before-fresh -- the old DB after the swap
    LogPath : string ; // <LiveDb>.fresh.log -- the child's stdout and stderr
    OldBytes: Int64  ; // size of LiveDb (+ -wal), 0 when absent
    NewBytes: Int64  ; // size of a part-built NewDb a re-run resumes, 0 when absent
    OldFiles: Int64  ; // files in LiveDb: the progress total (0 = unknown)
    Held    : Boolean; // LiveDb is open in another process
  end;

  /// <summary>What `index --all --fresh` was asked for.</summary>
  TFreshOptions = record
    Sequential : Boolean; // --sequential
    NoKeep     : Boolean; // --no-keep
    DryRun     : Boolean; // --dry-run
    Rebuild    : Boolean; // --rebuild: restart a part-built <db>.fresh from empty
    ProgressSec: Integer; // --progress-sec
    ConfigPath : string ; // --config, forwarded to the children
  end;

/// <summary>Maps the parsed command line onto the options of a fresh rebuild.</summary>
/// <param name="AArgs">The parsed `index --all --fresh` arguments.</param>
/// <returns>The fresh options; ProgressSec defaults to FRESH_PROGRESS_SEC.</returns>
function FreshOptionsOf(const AArgs: TArgs): TFreshOptions;

/// <summary>Runs `index --all --fresh`: preflight, then one child engine per platform library,
/// in parallel unless --sequential or free RAM says otherwise, each swapped in on success.</summary>
/// <param name="AItems">The buildable library plan items (one per platform).</param>
/// <param name="AOpt">The fresh options.</param>
/// <returns>0 all swapped in (or a clean dry run); 1 a platform failed (its old library stays
/// live); 2 refused by the preflight (held DB, another index run, no disk, nothing to build);
/// 4 stood down by stop-now.</returns>
/// <remarks>
/// Writes nothing with --dry-run. Prints one progress line per running platform every
/// ProgressSec seconds and a final line per platform. Not thread-safe; the CLI main thread.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.IndexRun.DoIndexAll (DRagLint.CLI.IndexRun.pas)</para>
/// <para>Calls: DRagLint.CLI.Common.AcquireIndexLock, DRagLint.CLI.Common.ReleaseIndexLock, DRagLint.CLI.LibraryFresh.GatherLibraries, DRagLint.CLI.LibraryFresh.PlanJobs, DRagLint.CLI.LibraryFresh.PrintPlan, DRagLint.CLI.LibraryFresh.RunChildren, DRagLint.CLI.LibraryFresh.WriteSummary, DRagLint.Core.ControlChannel.BatchChannelClose, DRagLint.Core.ControlChannel.BatchChannelOpen, DRagLint.Core.ControlChannel.BatchStandDownTaken, SetEnvironmentVariable, System.SysUtils.Now, Writeln</para>
/// <para>Returns: EXIT_REFUSED; WriteSummary(Libs, Runs, T0); CONTROL_EXIT_STOOD_DOWN</para>
/// <seealso cref="DRagLint.CLI.Common.AcquireIndexLock"/>
/// <seealso cref="DRagLint.CLI.Common.ReleaseIndexLock"/>
/// <seealso cref="DRagLint.CLI.LibraryFresh.GatherLibraries"/>
/// <seealso cref="DRagLint.CLI.LibraryFresh.PlanJobs"/>
/// <seealso cref="DRagLint.CLI.LibraryFresh.PrintPlan"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunLibraryFresh(const AItems: TArray<TPlanSection>; const AOpt: TFreshOptions): Integer;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Math,
  System.DateUtils,
  DRagLint.Core.ControlChannel, // dl:unit DRagLint.Core.ControlChannel accepted -- the stand-down exit code and message travel together
  DRagLint.Core.Interfaces,
  DRagLint.Core.JobObject,
  DRagLint.Core.Model, // dl:unit DRagLint.Core.Model accepted -- the product and extractor versions travel together (BatchChannelOpen)
  DRagLint.Index.Manifest,
  DRagLint.Storage.SQLite;

const
  SIDE_FILES   : array[0..2] of string = ('', '-wal', '-shm');
  BYTES_PER_MB = 1024 * 1024;
  MS_PER_SEC   = 1000;
  PCT          = 100;
  SEC_PER_MIN  = 60;
  SEC_PER_HOUR = 3600;
  CONNECT_MS   = 2000;
  HELD_MS      = 120000; { how long the test seam DRAGLINT_TEST_FRESH_HELD holds the run }
  EXIT_FAILED  = 1;
  EXIT_REFUSED = 2;
  READ_CHUNK   = 65536;
  HIGH_DWORD_SHIFT = 32;

type
  /// <summary>One running (or finished) child and what its log has said so far.</summary>
  TFreshRun = record
    Proc     : THandle;
    Pid      : Cardinal;
    Started  : TDateTime;
    Parsed   : Int64;
    Stage    : string;
    LogPos   : Int64;
    LogTail  : AnsiString;
    Done     : Boolean;
    ExitCode : Cardinal;
    Swapped  : Boolean;
    Outcome  : string;
  end;

function FreshOptionsOf(const AArgs: TArgs): TFreshOptions;
begin
  Result:= Default(TFreshOptions);
  Result.Sequential := AArgs.FreshSequential;
  Result.NoKeep     := AArgs.FreshNoKeep;
  Result.DryRun     := AArgs.DryRun;
  Result.Rebuild    := AArgs.Rebuild;
  Result.ProgressSec:= if AArgs.FreshProgressSec > 0 then AArgs.FreshProgressSec else FRESH_PROGRESS_SEC;
  Result.ConfigPath := AArgs.WorkspaceConfig;
end;

/// <summary>True when another process has APath open (an engine, the IDE plugin, an editor):
/// the file cannot be opened with no sharing.</summary>
/// <param name="APath">A database file; a missing file is not held.</param>
/// <returns>True on a sharing or lock violation.</returns>
function IsDbFileHeld(const APath: string): Boolean;
begin
  if not FileExists(APath) then Exit(False);
  var H: THandle:= CreateFile(PChar(APath), GENERIC_READ, 0, nil, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
  if H = INVALID_HANDLE_VALUE then
  begin
    var Err: DWORD:= GetLastError;
    Exit((Err = ERROR_SHARING_VIOLATION) or (Err = ERROR_LOCK_VIOLATION) or (Err = ERROR_ACCESS_DENIED));
  end;
  CloseHandle(H);
  Result:= False;
end;

function FileBytes(const APath: string): Int64;
var
  Data: TWin32FileAttributeData;
begin
  if not GetFileAttributesEx(PChar(APath), GetFileExInfoStandard, @Data) then Exit(0);
  Result:= (Int64(Data.nFileSizeHigh) shl HIGH_DWORD_SHIFT) or Data.nFileSizeLow;
end;

function MoveOne(const AFrom, ATo: string): Boolean;
begin
  Result:= MoveFileEx(PChar(AFrom), PChar(ATo), MOVEFILE_WRITE_THROUGH);
end;

{ Deletes APath; a file that is not there is success. AError names the file and the OS error. }
function DeleteIfPresent(const APath: string; out AError: string): Boolean;
begin
  AError:= '';
  if DeleteFile(APath) then Exit(True);
  var Code: DWORD:= GetLastError;
  Result:= (Code = ERROR_FILE_NOT_FOUND) or (Code = ERROR_PATH_NOT_FOUND);
  if not Result then AError:= APath + ': ' + SysErrorMessage(Code);
end;

{ Moves <AFrom><sfx> to <ATo><sfx> for the main file and its -wal/-shm. On a failure the
  files already moved go back, so the pair is never split. }
function MoveDbSet(const AFrom, ATo: string; out AError: string): Boolean;
begin
  AError:= '';
  var Moved: TArray<string>:= nil;
  for var Sfx in SIDE_FILES do
  begin
    if not FileExists(AFrom + Sfx) then Continue;
    if not MoveOne(AFrom + Sfx, ATo + Sfx) then
    begin
      AError:= Format('cannot move %s to %s: %s', [AFrom + Sfx, ATo + Sfx, SysErrorMessage(GetLastError)]);
      for var Back in Moved do MoveOne(ATo + Back, AFrom + Back);
      Exit(False);
    end;
    Moved:= Moved + [Sfx];
  end;
  Result:= True;
end;

/// <summary>Puts a finished fresh build in place of the live library.</summary>
/// <param name="ALib">The library; NewDb must exist and its child must have exited 0.</param>
/// <param name="AKeep">False (--no-keep) deletes AsideDb after a successful swap.</param>
/// <param name="AMessage">What happened, one line, for the summary.</param>
/// <returns>True when NewDb is now the live library.</returns>
/// <remarks>Order: an older AsideDb generation is deleted, LiveDb (+ -wal/-shm) is moved to
/// AsideDb, NewDb (+ -wal/-shm) is moved to LiveDb. A failure before the last step leaves
/// LiveDb in place; a failure of the last step moves AsideDb back. A held LiveDb is refused
/// before anything moves. Never leaves the platform without a library.</remarks>
function SwapFreshLibrary(const ALib: TFreshLibrary; AKeep: Boolean; out AMessage: string): Boolean; // dl:ok boolean-flag-parameter@33ab -- REVIEWED 2026-12-08 LIBFRESH: AKeep is the --no-keep option itself; keep and delete share the whole swap
var
  Err: string;
begin
  if not FileExists(ALib.NewDb) then
  begin
    AMessage:= 'not swapped: the new build ' + ALib.NewDb + ' is missing';
    Exit(False);
  end;
  var HadLive: Boolean:= FileExists(ALib.LiveDb);
  if HadLive then
  begin
    if IsDbFileHeld(ALib.LiveDb) then
    begin
      AMessage:= Format('built, NOT swapped: %s is held open by another process. Run `drag-lint ide-release --seconds 900` ' +
        'and `drag-lint stop-now --db %s`, then re-run the same command (every file is up to date, it only swaps)',
        [ALib.LiveDb, ALib.LiveDb]);
      Exit(False);
    end;
    { One generation kept: an older <db>.before-fresh makes room for this one. }
    for var Sfx in SIDE_FILES do
      if not DeleteIfPresent(ALib.AsideDb + Sfx, Err) then
      begin
        AMessage:= 'built, NOT swapped: cannot delete the older ' + Err;
        Exit(False);
      end;
    if not MoveDbSet(ALib.LiveDb, ALib.AsideDb, Err) then
    begin
      AMessage:= 'built, NOT swapped (old library untouched): ' + Err;
      Exit(False);
    end;
  end;
  if not MoveDbSet(ALib.NewDb, ALib.LiveDb, Err) then
  begin
    var Back: string;
    AMessage:= if HadLive and not MoveDbSet(ALib.AsideDb, ALib.LiveDb, Back) then
      Format('SWAP FAILED and the old library could not be moved back: %s; %s -- move %s to %s by hand', [Err, Back, ALib.AsideDb, ALib.LiveDb])
    else 'built, NOT swapped (old library restored): ' + Err;
    Exit(False);
  end;
  if not HadLive then AMessage:= 'swapped in (there was no old library)'
  else if AKeep then AMessage:= 'swapped in; old library kept as ' + ALib.AsideDb
  else
  begin
    AMessage:= 'swapped in; old library deleted (--no-keep)';
    for var Sfx in SIDE_FILES do
      if not DeleteIfPresent(ALib.AsideDb + Sfx, Err) then AMessage:= 'swapped in; --no-keep could not delete ' + Err;
  end;
  Result:= True;
end;

function FormatSpan(ASeconds: Double): string;
begin
  var S: Int64:= Max(0, Round(ASeconds));
  Result:= if S >= SEC_PER_HOUR then Format('%dh%.2dm', [S div SEC_PER_HOUR, (S mod SEC_PER_HOUR) div SEC_PER_MIN])
           else Format('%dm%.2ds', [S div SEC_PER_MIN, S mod SEC_PER_MIN]);
end;

function LibLabel(const ALib: TFreshLibrary): string;
begin
  Result:= Format('[%s %s]', [ALib.Section, ALib.Platform]);
end;

function CountLiveFiles(const ADb: string): Int64;
begin
  Result:= 0;
  if not FileExists(ADb) then Exit;
  try
    var Store: ISymbolStore:= TSQLiteSymbolStore.CreateReadable(ADb, {AReadOnly=}True);
    Result:= Store.CountFiles;
  except
    on E: Exception do Result:= 0; { unknown total: the progress line says so }
  end;
end;

function AvailPhysMB: Int64;
var
  MS: TMemoryStatusEx;
begin
  MS:= Default(TMemoryStatusEx);
  MS.dwLength:= SizeOf(MS);
  if not GlobalMemoryStatusEx(MS) then Exit(-1);
  Result:= Int64(MS.ullAvailPhys div BYTES_PER_MB);
end;

function FreeDiskMB(const ADir: string): Int64;
var
  FreeAvail, Total: Int64;
begin
  if not GetDiskFreeSpaceEx(PChar(ADir), FreeAvail, Total, nil) then Exit(-1);
  Result:= FreeAvail div BYTES_PER_MB;
end;

{ MB the new file needs beside the old one: the old size plus headroom, less what a part-built
  new file already holds; FRESH_DEFAULT_DB_MB when there is no old DB to measure. }
function NeedMB(const ALib: TFreshLibrary): Int64;
begin
  var Est: Int64:= if ALib.OldBytes > 0 then (ALib.OldBytes div BYTES_PER_MB) * (PCT + FRESH_DISK_HEADROOM_PCT) div PCT
                   else FRESH_DEFAULT_DB_MB;
  Result:= Max(0, Est - ALib.NewBytes div BYTES_PER_MB);
end;

{ Reads what the child appended to its log since the last call: per-file lines
  (` -> N symbols, N refs, N errors`) and `stage: <name> -- started`. }
procedure ReadChildLog(const ALib: TFreshLibrary; var ARun: TFreshRun);
var
  Buf: AnsiString;
  Got: DWORD;
begin
  var H: THandle:= CreateFile(PChar(ALib.LogPath), GENERIC_READ, FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE,
    nil, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
  if H = INVALID_HANDLE_VALUE then Exit;
  try
    if not SetFilePointerEx(H, ARun.LogPos, nil, FILE_BEGIN) then Exit;
    SetLength(Buf, READ_CHUNK);
    while ReadFile(H, Buf[1], READ_CHUNK, Got, nil) and (Got > 0) do
    begin
      Inc(ARun.LogPos, Got);
      ARun.LogTail:= ARun.LogTail + Copy(Buf, 1, Got);
    end;
  finally
    CloseHandle(H);
  end;
  var Lines: TArray<string>:= string(ARun.LogTail).Split([#10]);
  if Length(Lines) = 0 then Exit;
  ARun.LogTail:= AnsiString(Lines[High(Lines)]); { the unfinished last line waits for its end }
  for var I:= 0 to High(Lines) - 1 do
  begin
    var L: string:= Trim(Lines[I]);
    if L.Contains(' -> ') and L.Contains(' symbols, ') and L.Contains(' errors') then Inc(ARun.Parsed)
    else if L.StartsWith('stage: ') and L.Contains(' -- started') then
      ARun.Stage:= Copy(L, Length('stage: ') + 1, Pos(' --', L) - Length('stage: ') - 1);
  end;
end;

function ProgressLine(const ALib: TFreshLibrary; var ARun: TFreshRun): string;
begin
  ReadChildLog(ALib, ARun);
  var El: Double:= SecondsBetween(Now, ARun.Started);
  var Total: string:= if ALib.OldFiles > 0 then IntToStr(ALib.OldFiles) else '?';
  var Eta: string;
  if ARun.Stage <> '' then Eta:= 'post-parse stage=' + ARun.Stage
  else if (ARun.Parsed > 0) and (ALib.OldFiles > ARun.Parsed) then
  begin
    var Left: Double:= (ALib.OldFiles - ARun.Parsed) * El / ARun.Parsed;
    Eta:= Format('parse ETA %s (left %s)', [FormatDateTime('hh:nn', IncSecond(Now, Round(Left))), FormatSpan(Left)]);
  end
  else Eta:= 'parse, no ETA yet';
  Result:= Format('fresh %s running %s: %d/%s files, %s', [LibLabel(ALib), FormatSpan(El), ARun.Parsed, Total, Eta]);
end;

function ChildCommand(const ALib: TFreshLibrary; const AOpt: TFreshOptions): string;
begin
  Result:= Format('"%s" index --all --only "%s" --platform "%s" --jobs 1 --fresh-into "%s" --rule-cache-warm off',
    [ParamStr(0), ALib.Section, ALib.Platform, ALib.NewDb]);
  if AOpt.ConfigPath <> '' then Result:= Result + ' --config "' + AOpt.ConfigPath + '"';
  if AOpt.Rebuild then Result:= Result + ' --rebuild';
end;

{ Starts one child with stdout and stderr appended to its log. The child belongs to AJob (0 = none) from its first moment, so a
  run that is ended during the start leaves none behind. }
function SpawnChild(const ALib: TFreshLibrary; const AOpt: TFreshOptions; var ARun: TFreshRun; AJob: THandle): Boolean;
var
  SA: TSecurityAttributes;
  SI: TStartupInfoW;
  PI: TProcessInformation;
begin
  SA:= Default(TSecurityAttributes);
  SA.nLength:= SizeOf(SA);
  SA.bInheritHandle:= True;
  { A new build starts its log empty; a resumed one (a part-built .fresh, no --rebuild) appends. }
  var Disposition: DWORD:= if (ALib.NewBytes > 0) and not AOpt.Rebuild then OPEN_ALWAYS else CREATE_ALWAYS;
  var HLog: THandle:= CreateFile(PChar(ALib.LogPath), FILE_APPEND_DATA or SYNCHRONIZE,
    FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, @SA, Disposition, FILE_ATTRIBUTE_NORMAL, 0);
  if HLog = INVALID_HANDLE_VALUE then
  begin
    ARun.Outcome:= Format('cannot open the log %s: %s', [ALib.LogPath, SysErrorMessage(GetLastError)]);
    Exit(False);
  end;
  try
    ARun.LogPos:= FileBytes(ALib.LogPath); { a resumed build appends; count only this run's lines }
    SI:= Default(TStartupInfoW);
    SI.cb:= SizeOf(SI);
    SI.dwFlags:= STARTF_USESTDHANDLES;
    SI.hStdInput:= GetStdHandle(STD_INPUT_HANDLE);
    SI.hStdOutput:= HLog;
    SI.hStdError:= HLog;
    var Cmd: string:= ChildCommand(ALib, AOpt);
    UniqueString(Cmd);
    Result:= CreateProcessOwnHandles(nil, PChar(Cmd), CREATE_NO_WINDOW, SI, PI, AJob);
    if not Result then
    begin
      ARun.Outcome:= Format('cannot start the child engine: %s', [SysErrorMessage(GetLastError)]);
      Exit;
    end;
    CloseHandle(PI.hThread);
    ARun.Proc:= PI.hProcess;
    ARun.Pid:= PI.dwProcessId;
    ARun.Started:= Now;
  finally
    CloseHandle(HLog);
  end;
end;

function GatherLibraries(const AItems: TArray<TPlanSection>): TArray<TFreshLibrary>;
begin
  Result:= nil;
  for var It in AItems do
  begin
    var L: TFreshLibrary:= Default(TFreshLibrary);
    L.Section := It.Name;
    L.Platform:= It.Platform;
    L.LiveDb  := ExpandFileName(It.DbPath);
    L.NewDb   := L.LiveDb + FRESH_NEW_SUFFIX;
    L.AsideDb := L.LiveDb + FRESH_ASIDE_SUFFIX;
    L.LogPath := L.LiveDb + FRESH_LOG_SUFFIX;
    L.Held    := IsDbFileHeld(L.LiveDb);
    L.OldBytes:= FileBytes(L.LiveDb) + FileBytes(L.LiveDb + '-wal');
    L.NewBytes:= FileBytes(L.NewDb);
    if not L.Held then L.OldFiles:= CountLiveFiles(L.LiveDb);
    Result:= Result + [L];
  end;
end;

{ The disk verdict per volume; False when a volume cannot hold the new files beside the old. }
function CheckDisk(const ALibs: TArray<TFreshLibrary>; var ALines: TArray<string>): Boolean;
begin
  Result:= True;
  var Done: TArray<string>:= nil;
  for var L in ALibs do
  begin
    var Vol: string:= UpperCase(ExtractFileDrive(L.LiveDb));
    var Seen: Boolean:= False;
    for var D in Done do if D = Vol then Seen:= True;
    if Seen then Continue;
    Done:= Done + [Vol];
    var Need: Int64:= 0;
    for var M in ALibs do if UpperCase(ExtractFileDrive(M.LiveDb)) = Vol then Inc(Need, NeedMB(M));
    var Dir: string:= ExtractFilePath(L.LiveDb);
    while (Dir <> '') and not DirectoryExists(Dir) do Dir:= ExtractFilePath(ExcludeTrailingPathDelimiter(Dir));
    var Free: Int64:= FreeDiskMB(Dir);
    var Ok: Boolean:= (Free < 0) or (Free >= Need);
    ALines:= ALines + [Format('  preflight disk %s: need ~%d MB (new DBs beside the old, +%d%%), free %d MB: %s',
      [Vol, Need, FRESH_DISK_HEADROOM_PCT, Free, (if Ok then 'ok' else 'NOT ENOUGH')])];
    Result:= Result and Ok;
  end;
end;

{ How many children run at once: all, unless --sequential or the free RAM fits fewer. }
function PlanJobs(ACount: Integer; const AOpt: TFreshOptions; var ALines: TArray<string>): Integer;
begin
  var PerJob: Int64:= StrToInt64Def(GetEnvironmentVariable('DRAGLINT_FRESH_MB_PER_JOB'), FRESH_MB_PER_JOB);
  if PerJob < 1 then PerJob:= FRESH_MB_PER_JOB;
  var Avail: Int64:= AvailPhysMB;
  if AOpt.Sequential then Result:= 1
  else if Avail < 0 then Result:= ACount
  else Result:= Max(1, Min(Int64(ACount), Avail div PerJob));
  ALines:= ALines + [Format('  preflight RAM: free %d MB, ~%d MB per child: %d of %d fit at once', [Avail, PerJob,
    (if Avail < 0 then ACount else Min(Int64(ACount), Avail div PerJob)), ACount])];
  if (not AOpt.Sequential) and (Result < ACount) then
    ALines:= ALines + [Format('  WARNING: not enough free RAM for %d children at once -- running %d at a time%s', [ACount, Result,
      (if Result = 1 then ' (sequential)' else '')])];
  if (Avail >= 0) and (Avail < PerJob) then
    ALines:= ALines + ['  WARNING: less free RAM than one child needs -- expect paging; close other engines first'];
end;

{ A job object that kills its processes when its last handle closes; 0 when the OS refuses. }
function CreateKillOnCloseJob: THandle;
begin
  Result:= CreateJobObject(nil, nil);
  if Result = 0 then Exit;
  var JobInfo: TJobObjectExtendedLimitInformation:= Default(TJobObjectExtendedLimitInformation);
  JobInfo.BasicLimitInformation.LimitFlags:= JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
  if SetInformationJobObject(Result, JobObjectExtendedLimitInformation, @JobInfo, SizeOf(JobInfo)) then Exit;
  CloseHandle(Result);
  Result:= 0;
end;

procedure ForwardStandDown(const ARuns: TArray<TFreshRun>);
begin
  for var R in ARuns do
    if (R.Proc <> 0) and not R.Done then
    begin
      var Reply, Err: string;
      ControlRequest(ControlPipeNameFor(R.Pid), CONTROL_MSG_SHUTDOWN, CONNECT_MS, Reply, Err);
    end;
end;

{ Prints the plan and the preflight verdicts; True when the run must be refused. }
function PrintPlan(const ALibs: TArray<TFreshLibrary>; AJobs: Integer; const AOpt: TFreshOptions; // dl:ok data-clump@4eeb -- REVIEWED 2026-12-08 LIBFRESH: three private steps of one run; a record would only rename the run's own locals
  var APreflight: TArray<string>): Boolean;
begin
  var DiskOk: Boolean:= CheckDisk(ALibs, APreflight);
  var AnyHeld: Boolean:= False;
  Writeln(Format('fresh library rebuild: %d platform librar%s, %s%s', [Length(ALibs), (if Length(ALibs) = 1 then 'y' else 'ies'),
    (if AJobs >= Length(ALibs) then 'in parallel' else Format('%d at a time', [AJobs])), (if AOpt.DryRun then ' (dry run: nothing is written)' else '')]));
  for var L in ALibs do
  begin
    Writeln(Format('  %s live  %s (%s)', [LibLabel(L), L.LiveDb,
      (if FileExists(L.LiveDb) then Format('%d MB, %d files', [L.OldBytes div BYTES_PER_MB, L.OldFiles]) else 'absent')]));
    Writeln(Format('  %s new   %s%s', [LibLabel(L), L.NewDb,
      (if L.NewBytes > 0 then (if AOpt.Rebuild then ' (part-built; --rebuild restarts it)' else ' (part-built: resumed per file)') else '')]));
    Writeln(Format('  %s old-> %s%s', [LibLabel(L), L.AsideDb,
      (if AOpt.NoKeep then ' (deleted after the swap: --no-keep)' else if FileExists(L.AsideDb) then ' (replaces the older one there)' else ' (kept)')]));
    Writeln(Format('  %s log   %s', [LibLabel(L), L.LogPath]));
    Writeln(Format('  preflight held %s: %s', [LibLabel(L), (if L.Held then 'HELD by another process' else 'free')]));
    AnyHeld:= AnyHeld or L.Held;
  end;
  for var S in APreflight do Writeln(S);
  if AnyHeld then
  begin
    Writeln(ErrOutput, 'ERROR: --fresh refused: a library DB is held open by a running engine or the IDE plugin.');
    Writeln(ErrOutput, '  Release it first:  drag-lint ide-release --seconds 900   then   drag-lint stop-now --db <db>   (or shutdown --all --wait 30)');
  end;
  if not DiskOk then
    Writeln(ErrOutput, 'ERROR: --fresh refused: not enough free disk for the new library beside the old one (see preflight disk).');
  Result:= AnyHeld or not DiskOk;
  if AOpt.DryRun then Writeln(if Result then 'verdict: would REFUSE (exit 2)' else 'verdict: would run');
end;

{ A child ended: swap its build in on exit 0, else say what stays where. }
procedure ReapChild(const ALib: TFreshLibrary; var ARun: TFreshRun; const AOpt: TFreshOptions);
begin
  var Code: DWORD;
  if not GetExitCodeProcess(ARun.Proc, Code) then Code:= EXIT_FAILED;
  ReadChildLog(ALib, ARun);
  ARun.Done:= True;
  ARun.ExitCode:= Code;
  var El: string:= FormatSpan(SecondsBetween(Now, ARun.Started));
  if Code = 0 then
  begin
    var Msg: string;
    ARun.Swapped:= SwapFreshLibrary(ALib, not AOpt.NoKeep, Msg);
    ARun.Outcome:= Msg;
    Writeln(Format('fresh %s finished in %s, %d file(s) parsed: %s', [LibLabel(ALib), El, ARun.Parsed, Msg]));
    Exit;
  end;
  ARun.Outcome:= Format('child exit=%d -- old library untouched at %s; part-built %s kept (a re-run resumes it); log %s',
    [Code, ALib.LiveDb, ALib.NewDb, ALib.LogPath]);
  Writeln(Format('fresh %s FAILED after %s: %s', [LibLabel(ALib), El, ARun.Outcome]));
end;

{ Starts children until AJobs run at once or none is left; returns how many run. }
function StartChildren(const ALibs: TArray<TFreshLibrary>; var ARuns: TArray<TFreshRun>; var ANext: Integer;
  AJobs: Integer; AJob: THandle; const AOpt: TFreshOptions): Integer;
begin
  Result:= 0;
  for var R in ARuns do if (R.Proc <> 0) and not R.Done then Inc(Result);
  while (Result < AJobs) and (ANext <= High(ALibs)) do
  begin
    if SpawnChild(ALibs[ANext], AOpt, ARuns[ANext], AJob) then
    begin
      if GetEnvironmentVariable('DRAGLINT_TEST_FRESH_HELD') = '1' then Sleep(HELD_MS); { a test ends this process now }
      { a Windows that cannot start it in the job: tied afterwards }
      if (AJob <> 0) and not IsInJob(ARuns[ANext].Proc, AJob) then AssignProcessToJobObject(AJob, ARuns[ANext].Proc);
      Writeln(Format('fresh %s started pid=%d', [LibLabel(ALibs[ANext]), ARuns[ANext].Pid]));
      Inc(Result);
    end
    else
    begin
      ARuns[ANext].Done:= True;
      ARuns[ANext].ExitCode:= EXIT_FAILED;
      Writeln(Format('fresh %s FAILED to start: %s', [LibLabel(ALibs[ANext]), ARuns[ANext].Outcome]));
    end;
    Inc(ANext);
  end;
end;

{ Runs every child to its end (AJobs at once), printing progress every ProgressSec; True when a
  stand-down (or a failed wait) stopped the run early. }
function RunChildren(const ALibs: TArray<TFreshLibrary>; AJobs: Integer; const AOpt: TFreshOptions;
  out ARuns: TArray<TFreshRun>): Boolean;
begin
  SetLength(ARuns, Length(ALibs));
  for var I:= 0 to High(ARuns) do ARuns[I]:= Default(TFreshRun);
  var StoodDown: Boolean:= False;
  { Kill-on-close: a parent that is killed or interrupted takes its children with it, so no
    orphan keeps writing (and locking) a .fresh file the re-run wants to resume. }
  var Job: THandle:= CreateKillOnCloseJob;
  var NextToStart: Integer:= 0;
  try
    while True do
    begin
      var Running: Integer:= if StoodDown then 0 else StartChildren(ALibs, ARuns, NextToStart, AJobs, Job, AOpt);
      var Handles: TArray<THandle>:= nil;
      var Index  : TArray<Integer>:= nil;
      for var I:= 0 to High(ARuns) do
        if (ARuns[I].Proc <> 0) and not ARuns[I].Done then
        begin
          Handles:= Handles + [ARuns[I].Proc];
          Index:= Index + [I];
        end;
      Running:= Max(Running, Length(Handles));
      if Running = 0 then Break;
      Flush(Output);
      var W: DWORD:= WaitForMultipleObjects(Length(Handles), @Handles[0], False, DWORD(AOpt.ProgressSec) * MS_PER_SEC);
      if W < WAIT_OBJECT_0 + DWORD(Length(Handles)) then { WAIT_OBJECT_0 = 0 }
        ReapChild(ALibs[Index[W - WAIT_OBJECT_0]], ARuns[Index[W - WAIT_OBJECT_0]], AOpt)
      else if W = WAIT_TIMEOUT then
        for var I in Index do Writeln(ProgressLine(ALibs[I], ARuns[I]))
      else
      begin
        Writeln(ErrOutput, Format('ERROR: --fresh: waiting for the children failed: %s -- no library is swapped after this', [SysErrorMessage(GetLastError)]));
        for var I in Index do
        begin
          ARuns[I].Done:= True;
          ARuns[I].ExitCode:= EXIT_FAILED;
          ARuns[I].Outcome:= 'the wait for this child failed; its .fresh file stays for a re-run';
        end;
        StoodDown:= True;
      end;
      if (not StoodDown) and BatchStandDownTaken then
      begin
        StoodDown:= True;
        Writeln('fresh: stand-down requested -- the children stop between files; no library is swapped unless its child finished');
        ForwardStandDown(ARuns);
      end;
    end;
  finally
    for var R in ARuns do if R.Proc <> 0 then CloseHandle(R.Proc);
    if Job <> 0 then CloseHandle(Job); { every child has been reaped here, unless the wait failed }
  end;
  Result:= StoodDown;
end;

{ One summary line per platform; the exit code. }
function WriteSummary(const ALibs: TArray<TFreshLibrary>; const ARuns: TArray<TFreshRun>; AT0: TDateTime): Integer;
begin
  Result:= 0;
  Writeln(Format('fresh summary (%s):', [FormatSpan(SecondsBetween(Now, AT0))]));
  for var I:= 0 to High(ALibs) do
  begin
    var State: string:= if ARuns[I].Swapped then 'OK      ' else if ARuns[I].Outcome = '' then 'SKIPPED ' else 'FAILED  ';
    if not ARuns[I].Swapped then Result:= EXIT_FAILED;
    Writeln(Format('  %s %s %s', [State, LibLabel(ALibs[I]),
      (if ARuns[I].Outcome <> '' then ARuns[I].Outcome else 'not started (stand-down); old library untouched')]));
  end;
end;

function RunLibraryFresh(const AItems: TArray<TPlanSection>; const AOpt: TFreshOptions): Integer;
var
  Preflight: TArray<string>;
  StoodDown: Boolean;
begin
  if Length(AItems) = 0 then
  begin
    Writeln(ErrOutput, 'ERROR: --fresh: no platform library to build (no library section in the manifest, or --platform matched none)');
    Exit(EXIT_REFUSED);
  end;
  var Libs: TArray<TFreshLibrary>:= GatherLibraries(AItems);
  Preflight:= nil;
  var Jobs: Integer:= PlanJobs(Length(Libs), AOpt, Preflight);
  if PrintPlan(Libs, Jobs, AOpt, Preflight) then Exit(EXIT_REFUSED);
  if AOpt.DryRun then Exit(0);

  { No other index run may write a live library while its replacement is built. }
  var Locked: TArray<string>:= nil;
  var ChannelOpen: Boolean:= False;
  try
    for var L in Libs do
    begin
      if not AcquireIndexLock(L.LiveDb, False, 'index --fresh') then Exit(EXIT_REFUSED);
      Locked:= Locked + [L.LiveDb];
    end;
    var AllDbs: TArray<string>:= nil;
    for var L in Libs do AllDbs:= AllDbs + [L.LiveDb, L.NewDb];
    BatchChannelOpen('index', AllDbs, DRAGLINT_VERSION, DRAGLINT_EXTRACTOR_VERSION);
    ChannelOpen:= True;
    SetEnvironmentVariable(TManifestIO.SHADOW_NOTED_ENV, '1');
    var T0: TDateTime:= Now;
    var Runs: TArray<TFreshRun>;
    StoodDown:= RunChildren(Libs, Jobs, AOpt, Runs);
    Result:= WriteSummary(Libs, Runs, T0);
    if StoodDown and BatchStandDownTaken then Result:= CONTROL_EXIT_STOOD_DOWN;
  finally
    if ChannelOpen then BatchChannelClose;
    for var U in Locked do ReleaseIndexLock(U);
  end;
end;

end.
