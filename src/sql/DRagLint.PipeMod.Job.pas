unit DRagLint.PipeMod.Job;

(* drag-lint 1.67 lane PIPEMOD-HOST (SPEC-PIPEMOD sections 3.4, 3.7, 3.8, 4 S2 / S4 / S6, 5.1, 5.2): the job runner of
   `data export` / `data resume` / `data discard`, and its journal.

   A job moves every selected table of a SOURCE module into a SINK module (the CSV module: a NEW folder of TABLE.csv
   + export.json). The runner RELAYS the frames: each R frame (and the B frames of its blobs) goes from the source's
   stdout to the sink's stdin undecoded while the host computes the table chain (3.4) -- the host is the judge; the
   next batch is relayed only after the sink's ack (window 1), and only after the ack is the BATCH line appended and
   flushed. So the journal never claims more than the target holds, and the target holds at most ONE batch more than
   the journal (an ack lost in a crash).

   Job directory: <out>\.dl-data-job\ -- journal.txt (lines 'yyyy-mm-dd hh:nn:ss WORD detail', 7-bit ASCII, each one
   flushed with FlushFileBuffers), job.json (what was asked; never a credential: the connection is named by its file
   or environment variable), job.lock (held for the run, share-read only: a second runner reads the pid and is refused
   'job is running (pid N)'), job.log (module stderr and progress), tmp\ (the only temp folder the modules get, S10).
   Names the CSV module owns there (job.id, *.len, *.tmp) are never used by the host.

   Detail values are encoded (PmJournalValue): a space, '%', '=' or any byte outside 7-bit printable ASCII becomes
   %XX of its UTF-8 bytes, so every field is one key=value token.

   Resume (3.8), per table, in this order: TABLE-DONE -> skipped; the source count must equal the count journaled
   at TABLE-BEGIN, else 'source changed since the interrupted run -- discard the target and build again'; a table
   whose source cannot deliver a deterministic order (no key, or no order-by capability) restarts from row 0
   (truncate); the sink's count must equal the journal's rows_total, else truncate + restart (the lost-ack batch, a
   hand edit: no guessing which rows are there); otherwise read with skip_rows = rows_total, the chain restarted from
   the journaled one, write-begin with first_batch = the next batch number. The optional --resume-verify of 3.8 step 6
   is not in 1.67.

   Cancel (3.7): Ctrl+C sets the cancel flag (a second Ctrl+C kills the host -- and with it every module, through
   their job objects). The relay notices it between frames, waits for the ack of a batch already sent, sends cancel to
   both modules, journals CANCELLED and stops; a cancelled job resumes exactly like a crashed one. A maintenance
   stand-down (`drag-lint stop-now --db <out dir>`, v167 TAILS167B B5) reaches the same path through PmSetCancelProbe. *)

interface

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  DRagLint.PipeMod.Protocol,
  DRagLint.PipeMod.Driver,
  DRagLint.PipeMod.Client;

const
  /// <summary>The job folder inside an export's output folder.</summary>
  PM_JOB_DIR = '.dl-data-job';
  /// <summary>The journal file in the job folder.</summary>
  PM_JOB_JOURNAL = 'journal.txt';
  /// <summary>The job description file in the job folder.</summary>
  PM_JOB_FILE = 'job.json';
  /// <summary>The lock file in the job folder.</summary>
  PM_JOB_LOCK = 'job.lock';
  /// <summary>The job log (module stderr, progress) in the job folder.</summary>
  PM_JOB_LOG = 'job.log';
  /// <summary>The temp folder of the modules inside the job folder (S10).</summary>
  PM_JOB_TMP = 'tmp';
  /// <summary>Format tag of job.json.</summary>
  PM_JOB_FORMAT = 'dl-data job 1';
  /// <summary>The sink kind of data export (the default of --to).</summary>
  PM_SINK_KIND_CSV = 'csv';
  /// <summary>The sink kind of data export --to excel (2.4 XLSXW24): one NEW workbook &lt;output&gt;\&lt;leaf&gt;.xlsx.
  /// </summary>
  PM_SINK_KIND_EXCEL = 'excel';

  /// <summary>Journal word: the job created its output folder (first line).</summary>
  PM_J_CREATED = 'CREATED';
  /// <summary>Journal word: a module of the run (role, kind, path, version, protocol, bitness, pid).</summary>
  PM_J_MODULE = 'MODULE';
  /// <summary>Journal word: a table starts (source_rows, columns, order_by, shape).</summary>
  PM_J_TABLE_BEGIN = 'TABLE-BEGIN';
  /// <summary>Journal word: one batch acknowledged by the sink.</summary>
  PM_J_BATCH = 'BATCH';
  /// <summary>Journal word: a table is complete and its counts agree.</summary>
  PM_J_TABLE_DONE = 'TABLE-DONE';
  /// <summary>Journal word: the run was cancelled.</summary>
  PM_J_CANCELLED = 'CANCELLED';
  /// <summary>Journal word: the run failed.</summary>
  PM_J_FAILED = 'FAILED';
  /// <summary>Journal word: a table resumes (from_rows) or restarts (reason).</summary>
  PM_J_RESUMED = 'RESUMED';
  /// <summary>Journal word: the whole export is complete (last line).</summary>
  PM_J_EXPORTED = 'EXPORTED';
  /// <summary>Journal word: a sink with cap finish built its target (file, bytes, sha256); written before EXPORTED.
  /// </summary>
  PM_J_FINISHED = 'FINISHED';

  /// <summary>Exit code: done.</summary>
  PM_JOB_EXIT_OK = 0;
  /// <summary>Exit code: done, with module warnings (nothing lost).</summary>
  PM_JOB_EXIT_WARNINGS = 1;
  /// <summary>Exit code: refused or failed.</summary>
  PM_JOB_EXIT_REFUSED = 2;

  /// <summary>Host refusal: another runner holds the job.</summary>
  E_JOB_RUNNING = 'E_JOB_RUNNING';
  /// <summary>Host refusal: the output folder exists and is not empty.</summary>
  E_TARGET_NOT_NEW = 'E_TARGET_NOT_NEW';
  /// <summary>Host refusal: the folder is not a data job (or not one this host can resume / discard).</summary>
  E_NOT_A_JOB = 'E_NOT_A_JOB';
  /// <summary>Host refusal: the source differs from the interrupted run's.</summary>
  E_SOURCE_CHANGED = 'E_SOURCE_CHANGED';
  /// <summary>Host refusal: a requested table does not exist or cannot be exported.</summary>
  E_TABLE = 'E_TABLE';

type
  /// <summary>One journal line.</summary>
  TPmJournalLine = record
    /// <summary>'yyyy-mm-dd hh:nn:ss'.</summary>
    Stamp: string;
    /// <summary>The word (PM_J_...).</summary>
    Word: string;
    /// <summary>The detail (key=value tokens).</summary>
    Detail: string;
    /// <summary>A decoded key=value field of the detail.</summary>
    /// <param name="pKey">The key.</param>
    /// <returns>The value; '' when absent.</returns>
    function Field(const pKey: string): string;
    /// <summary>An integer field.</summary>
    /// <param name="pKey">The key.</param>
    /// <param name="pDefault">Value when absent or not a number.</param>
    /// <returns>The value.</returns>
    function IntField(const pKey: string; pDefault: Int64): Int64;
  end;

  /// <summary>The append-only journal of one job (5.2).</summary>
  /// <remarks>
  /// Every Add is written and flushed (FlushFileBuffers) before it returns. Readers may open the file while
  /// it is written (share read).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.PipeMod.Job.pas) ?, DRagLint.PipeMod.Job.PmDiscardExport (DRagLint.PipeMod.Job.pas), DRagLint.PipeMod.Job.TPmExportJob.OpenJobFiles (DRagLint.PipeMod.Job.pas), DRagLint.PipeMod.Job.TPmExportJob.Resume (DRagLint.PipeMod.Job.pas)</para>
  /// <para>Used in units: DRagLint.PipeMod.Job</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPmJournal = class
  private
    FStream: TFileStream;
  public
    /// <summary>Opens (creates) the journal for appending.</summary>
    /// <param name="pPath">The file.</param>
    constructor Create(const pPath: string);
    /// <summary>Closes the file.</summary>
    destructor Destroy; override;
    /// <summary>Appends one line and flushes it to the disk.</summary>
    /// <param name="pWord">PM_J_...</param>
    /// <param name="pDetail">key=value tokens, each value already encoded with PmJournalValue.</param>
    procedure Add(const pWord, pDetail: string);
    /// <summary>Reads every line of a journal.</summary>
    /// <param name="pPath">The file.</param>
    /// <returns>The lines in order; a torn last line is dropped.</returns>
    class function Load(const pPath: string): TArray<TPmJournalLine>; static;
  end;

  /// <summary>The lock of one job folder (one runner per job, 5.2).</summary>
  TPmJobLock = class
  private
    FHandle: THandle;
  public
    /// <summary>Takes the lock (job.lock, write access, shared for reading only) and writes this pid into it.</summary>
    /// <param name="pJobDir">The job folder.</param>
    /// <exception cref="EPipeModError">E_JOB_RUNNING 'job is running (pid N)' when another runner holds it.</exception>
    constructor Create(const pJobDir: string);
    /// <summary>Releases the lock (the file stays).</summary>
    destructor Destroy; override;
  end;

  /// <summary>Where a table stands according to the journal.</summary>
  TPmTableState = record
    /// <summary>The table.</summary>
    Table: string;
    /// <summary>A TABLE-BEGIN line exists.</summary>
    Begun: Boolean;
    /// <summary>A TABLE-DONE line exists (after the last TABLE-BEGIN).</summary>
    Done: Boolean;
    /// <summary>source_rows of the last TABLE-BEGIN.</summary>
    SourceRows: Int64;
    /// <summary>shape of the last TABLE-BEGIN.</summary>
    Shape: string;
    /// <summary>rows_total of the last BATCH (0 without one).</summary>
    RowsTotal: Int64;
    /// <summary>Batches acknowledged since the last TABLE-BEGIN.</summary>
    Batches: Int64;
    /// <summary>The batch number the next batch gets.</summary>
    NextBatch: Cardinal;
    /// <summary>chain of the last BATCH ('' = the table's initial chain).</summary>
    Chain: string;
  end;

  /// <summary>One table of an export run (report and --json).</summary>
  TPmExportTable = record
    /// <summary>The table.</summary>
    Name: string;
    /// <summary>Columns read.</summary>
    Columns: Integer;
    /// <summary>order_by sent to the source ('' = none).</summary>
    OrderBy: string;
    /// <summary>count of the source.</summary>
    SourceRows: Int64;
    /// <summary>Rows in the target at the end.</summary>
    Rows: Int64;
    /// <summary>Batches in the target at the end.</summary>
    Batches: Int64;
    /// <summary>The table chain (hex).</summary>
    Chain: string;
    /// <summary>planned / refused / done / skipped (done before a resume) / resumed / restarted / failed /
    /// cancelled.</summary>
    Status: string;
    /// <summary>Why (refused / failed / restarted).</summary>
    Note: string;
    /// <summary>The sheet the table becomes (--to excel; '' for csv).</summary>
    Sheet: string;
  end;

  /// <summary>What a data export (or a resume) is asked to do.</summary>
  TPmExportOptions = record
    /// <summary>Source module kind.</summary>
    Kind: string;
    /// <summary>Source module exe (resolved).</summary>
    SourceExe: string;
    /// <summary>Sink module exe (resolved).</summary>
    SinkExe: string;
    /// <summary>Sink kind: PM_SINK_KIND_CSV ('' = csv) or PM_SINK_KIND_EXCEL.</summary>
    SinkKind: string;
    /// <summary>The source connection object; NOT owned.</summary>
    Conn: TJSONObject;
    /// <summary>The file the connection came from (recorded for resume), or ''.</summary>
    ConnFile: string;
    /// <summary>The environment variable the connection came from (recorded for resume), or ''.</summary>
    ConnEnv: string;
    /// <summary>Tables to export; empty = every table the source lists.</summary>
    Tables: TArray<string>;
    /// <summary>The NEW output folder.</summary>
    OutDir: string;
    /// <summary>Rows per batch (default 1000, R5).</summary>
    BatchRows: Integer;
    /// <summary>False = dry run: plan only, nothing written.</summary>
    Apply: Boolean;
    /// <summary>Host timeouts.</summary>
    Timeouts: TPmTimeouts;
  end;

  /// <summary>The outcome of a run.</summary>
  TPmExportResult = record
    /// <summary>'export' or 'resume'.</summary>
    Verb: string;
    /// <summary>PM_JOB_EXIT_...</summary>
    ExitCode: Integer;
    /// <summary>Refusal code ('' when none).</summary>
    Code: string;
    /// <summary>The refusal line 'data: REFUSED code kind table: msg' ('' when none).</summary>
    Refusal: string;
    /// <summary>Output folder.</summary>
    OutDir: string;
    /// <summary>Job folder ('' for a dry run).</summary>
    JobDir: string;
    /// <summary>Job id ('' for a dry run).</summary>
    JobId: string;
    /// <summary>True when rows were written (apply / resume).</summary>
    Applied: Boolean;
    /// <summary>The tables.</summary>
    Tables: TArray<TPmExportTable>;
    /// <summary>MODULE details ('role=.. kind=.. ...').</summary>
    Modules: TArray<string>;
    /// <summary>Module warnings.</summary>
    Warnings: TArray<string>;
    /// <summary>What a sink with cap finish reported ('file=.. bytes=.. sha256=..'; '' otherwise).</summary>
    Finished: string;
    /// <summary>The --json object.</summary>
    /// <param name="pKind">The source kind.</param>
    /// <returns>A new object; the caller owns it.</returns>
    function ToJson(const pKind: string): TJSONObject;
  end;

  /// <summary>Runs one export job: a dry run, a new export, or the resume of an interrupted one.</summary>
  /// <remarks>
  /// Not thread-safe; one instance per run. Module stderr and progress go to job.log and to the log proc.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.Data.RunJob (DRagLint.CLI.Data.pas)</para>
  /// <para>Used in units: DRagLint.CLI.Data</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPmExportJob = class  // dl:ok high-response@8dbe -- REVIEWED 2026-12-05 v167 PIPEMOD-HOST: the job runner orchestrates two protocol clients, the journal, the lock and the job files; the RFC counts those calls
  private
    FOpt: TPmExportOptions;
    FLog: TPmLogProc;
    FLogFile: TStreamWriter;
    FJournal: TPmJournal;
    FLock: TPmJobLock;
    FSource: TPipeModClient;
    FSink: TPipeModClient;
    FJobId: string;
    FJobDir: string;
    FResult: TPmExportResult;
    procedure Log(const pLine: string);
    function LogProc: TPmLogProc;
    function Job: TPipeModJob;
    procedure StartSource;
    procedure StartSink;
    procedure JournalModule(const pRole: string; const pClient: TPipeModClient; const pExe: string);
    procedure Journal(const pWord, pDetail: string);
    function Plan(out pInfos: TArray<TPipeModTableInfo>): Boolean;
    procedure CopyTable(var pTable: TPmExportTable; const pInfo: TPipeModTableInfo; pSkipRows, pBatchesBefore: Int64;
      pFirstBatch: Cardinal; const pChain: string);
    procedure BeginTable(var pTable: TPmExportTable; const pInfo: TPipeModTableInfo);
    procedure Refuse(const E: EPipeModError; const pKind: string);
    procedure StopModules(pCancel: Boolean);
    procedure OpenJobFiles(pCreate: Boolean);
    procedure WriteJobFile(const pStatus: string);
    function Finish: TPmExportResult;
    function SinkRows(const pTable: string): Int64;
    function SinkKind: string;
    function PlanSink(const pInfos: TArray<TPipeModTableInfo>): Boolean;
    procedure FinishSink;
  public
    /// <summary>Prepares a run.</summary>
    /// <param name="pOptions">What to do; the Conn object must outlive the run.</param>
    /// <param name="pLog">Console log (stderr lines); nil = none.</param>
    constructor Create(const pOptions: TPmExportOptions; const pLog: TPmLogProc);
    /// <summary>Kills any module still running and releases the job files.</summary>
    destructor Destroy; override;
    /// <summary>A dry run (Apply = False: tables, counts, refusals; nothing written) or a new export.</summary>
    /// <returns>The outcome; ExitCode 0 / 1 / 2.</returns>
    function Run: TPmExportResult;
    /// <summary>Resumes an interrupted export (3.8).</summary>
    /// <param name="pOutDir">The export's output folder (holding .dl-data-job).</param>
    /// <returns>The outcome.</returns>
    function Resume(const pOutDir: string): TPmExportResult;
  end;

/// <summary>Finds the output folder of a job from either the output folder or its .dl-data-job folder.</summary>
/// <param name="pDir">The folder given on the command line.</param>
/// <param name="pOutDir">The output folder.</param>
/// <returns>False when neither holds a job.json.</returns>
function PmLocateJob(const pDir: string; out pOutDir: string): Boolean;

/// <summary>Reads job.json of an output folder.</summary>
/// <param name="pOutDir">The output folder.</param>
/// <returns>A new object; the caller owns it.</returns>
/// <exception cref="EPipeModError">E_NOT_A_JOB when it is missing, unreadable or of another format.</exception>
function PmReadJobFile(const pOutDir: string): TJSONObject;

/// <summary>Deletes a job-owned export folder (data discard).</summary>
/// <param name="pDir">The output folder or its .dl-data-job folder.</param>
/// <param name="pMessage">What was done, or the refusal line.</param>
/// <returns>PM_JOB_EXIT_OK, or PM_JOB_EXIT_REFUSED when the folder is not provably the job's own (no CREATED line
/// for this folder, a running job, or an entry the job did not write).</returns>
function PmDiscardExport(const pDir: string; out pMessage: string): Integer;

/// <summary>Clears the job cancel flag.</summary>
procedure PmResetCancel;

/// <summary>Installs (or removes) the console handler that turns the first Ctrl+C / Ctrl+Break into a cancel.</summary>
/// <param name="pInstall">True installs, False removes.</param>
procedure PmCancelOnCtrlC(pInstall: Boolean);

/// <summary>Registers a second cancel source that the relay polls beside the Ctrl+C flag (the CLI's maintenance
/// stand-down, v167 TAILS167B B5); nil removes it.</summary>
/// <param name="pProbe">Answers True once the run must stop. Called on the relay's thread between frames; once it has
/// answered True the cancel flag is set, so it is not asked again.</param>
/// <remarks>
/// Process-wide, like the Ctrl+C flag; PmResetCancel does not remove it.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Data.RunJob (DRagLint.CLI.Data.pas)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure PmSetCancelProbe(const pProbe: TFunc<Boolean>);

implementation

uses
  DRagLint.Core.DirWalk,
  Winapi.Windows,
  System.IOUtils,
  System.Math,
  System.StrUtils,
  System.SyncObjs,
  System.Hash,
  System.Generics.Collections,
  DRagLint.Core.Model,
  DRagLint.PipeMod.Wire,
  DRagLint.PipeMod.XlsxNames;


const
  STAMP_FORMAT = 'yyyy-mm-dd hh:nn:ss';
  STAMP_LEN = 19;
  EMPTY_TOKEN = '-';
  PROGRESS_MS = 5000;
  MS_PER_SECOND = 1000;
  CSV_EXT = '.csv';
  EXPORT_JSON = 'export.json';
  JOB_FILE_NEW = 'job.json.new';
  STATUS_RUNNING = 'running';
  STATUS_DONE = 'done';
  STATUS_FAILED = 'failed';
  ROLE_SOURCE = 'source';
  ROLE_SINK = 'sink';
  KEY_CONN_DIRECTORY = 'directory';
  KEY_CONN_FILE = 'file';
  TMP_EXT = '.tmp';
  HEX_DIGITS = '0123456789ABCDEF';
  HEX_RADIX = 16;
  FIRST_PRINTABLE = #33;
  ESCAPE_LEN = 3;
  BYTE_MASK = $FF;
  JOB_ID_HASH_CHARS = 8;
  SHAPE_HASH_CHARS = 16;
  LAST_PRINTABLE = #126;

var
  GCancel: Integer;
  GCtrlLock: TCriticalSection;
  GCancelProbe: TFunc<Boolean>;

{ ---- cancel ---- }

procedure PmResetCancel;
begin
  TInterlocked.Exchange(GCancel, 0);
end;

function PmCancelRequested: Boolean;
begin
  Result := TInterlocked.CompareExchange(GCancel, 0, 0) <> 0;
  if not Result and Assigned(GCancelProbe) and GCancelProbe() then
  begin
    TInterlocked.Exchange(GCancel, 1);
    Result := True;
  end;
end;

procedure PmSetCancelProbe(const pProbe: TFunc<Boolean>);
begin
  GCancelProbe := pProbe;
end;

function CtrlHandler(pCtrl: DWORD): BOOL; stdcall;
begin
  Result := False;
  if (pCtrl = CTRL_C_EVENT) or (pCtrl = CTRL_BREAK_EVENT) then
    Result := TInterlocked.Exchange(GCancel, 1) = 0; { the first one cancels; the second one kills the host }
end;

procedure PmCancelOnCtrlC(pInstall: Boolean);
begin
  GCtrlLock.Enter;
  try
    SetConsoleCtrlHandler(@CtrlHandler, pInstall);
  finally
    GCtrlLock.Leave;
  end;
end;

{ ---- journal values ---- }

{ One journal token: space, '%', '=' and anything outside 7-bit printable ASCII become %XX of the UTF-8 bytes; '' is '-'. }
function PmJournalValue(const pText: string): string;
var
  VBytes: TBytes;
  VBuilder: TStringBuilder;
begin
  if pText = '' then
    Exit(EMPTY_TOKEN);
  VBytes := TEncoding.UTF8.GetBytes(pText);
  VBuilder := TStringBuilder.Create;
  try
    for var VByte in VBytes do
      if InRange(VByte, Ord(FIRST_PRINTABLE), Ord(LAST_PRINTABLE)) and (VByte <> Ord('%')) and
        (VByte <> Ord('=')) then
        VBuilder.Append(Char(VByte))
      else
        VBuilder.Append('%').Append(HEX_DIGITS[VByte div HEX_RADIX + 1]).Append(HEX_DIGITS[VByte mod HEX_RADIX + 1]);
    Result := VBuilder.ToString;
  finally
    VBuilder.Free;
  end;
end;

{ The inverse of PmJournalValue. }
function PmJournalValueDecode(const pToken: string): string;
var
  VBytes: TBytes;
  i, VHi, VLo: Integer;
begin
  if pToken = EMPTY_TOKEN then
    Exit('');
  VBytes := nil;
  i := 1;
  while i <= Length(pToken) do
  begin
    VHi := if (pToken[i] = '%') and (i + ESCAPE_LEN - 1 <= Length(pToken)) then Pos(UpCase(pToken[i + 1]), HEX_DIGITS) else 0;
    VLo := if VHi > 0 then Pos(UpCase(pToken[i + 2]), HEX_DIGITS) else 0;
    if (VHi > 0) and (VLo > 0) then
    begin
      VBytes := VBytes + [Byte((VHi - 1) * HEX_RADIX + (VLo - 1))];
      Inc(i, ESCAPE_LEN);
    end
    else
    begin
      VBytes := VBytes + [Byte(Ord(pToken[i]) and BYTE_MASK)];
      Inc(i);
    end;
  end;
  Result := TEncoding.UTF8.GetString(VBytes);
end;

function JV(const pText: string): string; inline;
begin
  Result := PmJournalValue(pText);
end;

{ ---- TPmJournalLine ---- }

function TPmJournalLine.Field(const pKey: string): string;
begin
  for var VToken in Detail.Split([' '], TStringSplitOptions.ExcludeEmpty) do
    if StartsStr(pKey + '=', VToken) then
      Exit(PmJournalValueDecode(Copy(VToken, Length(pKey) + 2, MaxInt)));
  Result := '';
end;

function TPmJournalLine.IntField(const pKey: string; pDefault: Int64): Int64;
begin
  if not TryStrToInt64(Field(pKey), Result) then
    Result := pDefault;
end;

{ ---- TPmJournal ---- }

constructor TPmJournal.Create(const pPath: string);
begin
  inherited Create;
  FStream := TFileStream.Create(pPath, (if TFile.Exists(pPath) then fmOpenReadWrite else fmCreate) or fmShareDenyWrite);
  FStream.Seek(0, soEnd);
end;

destructor TPmJournal.Destroy;
begin
  FStream.Free;
  inherited;
end;

procedure TPmJournal.Add(const pWord, pDetail: string);
var
  VBytes: TBytes;
begin
  VBytes := TEncoding.ASCII.GetBytes(PmAscii(FormatDateTime(STAMP_FORMAT, Now) + ' ' + pWord + ' ' + pDetail) +
    sLineBreak);
  FStream.WriteBuffer(VBytes, Length(VBytes));
  FlushFileBuffers(FStream.Handle);
end;

class function TPmJournal.Load(const pPath: string): TArray<TPmJournalLine>;
var
  VStream: TFileStream;
  VBytes: TBytes;
  VText: string;
  VLine: TPmJournalLine;
  VRest: string;
  VAt: Integer;
begin
  Result := nil;
  if not TFile.Exists(pPath) then
    Exit;
  VStream := TFileStream.Create(pPath, fmOpenRead or fmShareDenyNone);
  try
    SetLength(VBytes, VStream.Size);
    if Length(VBytes) > 0 then
      VStream.ReadBuffer(VBytes[0], Length(VBytes));
  finally
    VStream.Free;
  end;
  VText := TEncoding.ASCII.GetString(VBytes);
  if not VText.EndsWith(#10) then
    VText := Copy(VText, 1, LastDelimiter(#10, VText)); { a torn last line is not a line }
  for var VRaw in VText.Split([#10], TStringSplitOptions.ExcludeEmpty) do
  begin
    VRest := Trim(VRaw);
    if Length(VRest) <= STAMP_LEN then
      Continue;
    VLine := Default(TPmJournalLine);
    VLine.Stamp := Copy(VRest, 1, STAMP_LEN);
    VRest := Trim(Copy(VRest, STAMP_LEN + 1, MaxInt));
    VAt := Pos(' ', VRest);
    if VAt = 0 then
      VLine.Word := VRest
    else
    begin
      VLine.Word := Copy(VRest, 1, VAt - 1);
      VLine.Detail := Trim(Copy(VRest, VAt + 1, MaxInt));
    end;
    Result := Result + [VLine];
  end;
end;

{ ---- TPmJobLock ---- }

constructor TPmJobLock.Create(const pJobDir: string);
var
  VPath, VPid: string;
  VBytes: TBytes;
  VRead, VWritten: DWORD;
  VOther: THandle;
begin
  inherited Create;
  VPath := TPath.Combine(pJobDir, PM_JOB_LOCK);
  FHandle := CreateFile(PChar(VPath), GENERIC_READ or GENERIC_WRITE, FILE_SHARE_READ, nil, OPEN_ALWAYS,
    FILE_ATTRIBUTE_NORMAL, 0);
  if FHandle = INVALID_HANDLE_VALUE then
  begin
    VPid := '?';
    VOther := CreateFile(PChar(VPath), GENERIC_READ, FILE_SHARE_READ or FILE_SHARE_WRITE, nil, OPEN_EXISTING,
      FILE_ATTRIBUTE_NORMAL, 0);
    if VOther <> INVALID_HANDLE_VALUE then
      try
        SetLength(VBytes, MAX_PATH);
        if ReadFile(VOther, VBytes[0], Length(VBytes), VRead, nil) then
          VPid := Trim(TEncoding.ASCII.GetString(VBytes, 0, VRead));
      finally
        CloseHandle(VOther);
      end;
    FHandle := 0;
    raise EPipeModError.CreateCode(E_JOB_RUNNING, Format('job is running (pid %s): %s', [VPid, pJobDir]));
  end;
  VBytes := TEncoding.ASCII.GetBytes(IntToStr(GetCurrentProcessId));
  SetFilePointer(FHandle, 0, nil, FILE_BEGIN);
  SetEndOfFile(FHandle);
  if not WriteFile(FHandle, VBytes[0], Length(VBytes), VWritten, nil) then
    RaiseLastOSError;
  FlushFileBuffers(FHandle);
end;

destructor TPmJobLock.Destroy;
begin
  if (FHandle <> 0) and (FHandle <> INVALID_HANDLE_VALUE) then
    CloseHandle(FHandle);
  inherited;
end;

{ ---- journal replay ---- }

{ Replays a journal into one state per table, in the order of their first TABLE-BEGIN; a later TABLE-BEGIN (a
  resume or a restart) starts the table's state again from its from_rows / from_batches / first_batch / from_chain. }
function PmTableStates(const pLines: TArray<TPmJournalLine>): TArray<TPmTableState>;
var
  VIndex: TDictionary<string, Integer>;
  VAt: Integer;
  VTable: string;
begin
  Result := nil;
  VIndex := TDictionary<string, Integer>.Create;
  try
    for var VLine in pLines do
    begin
      if not MatchStr(VLine.Word, [PM_J_TABLE_BEGIN, PM_J_BATCH, PM_J_TABLE_DONE]) then
        Continue;
      VTable := VLine.Field('table');
      if not VIndex.TryGetValue(VTable, VAt) then
      begin
        VAt := Length(Result);
        Result := Result + [Default(TPmTableState)];
        Result[VAt].Table := VTable;
        VIndex.Add(VTable, VAt);
      end;
      if VLine.Word = PM_J_TABLE_BEGIN then
      begin
        Result[VAt] := Default(TPmTableState);
        Result[VAt].Table := VTable;
        Result[VAt].Begun := True;
        Result[VAt].SourceRows := VLine.IntField('source_rows', -1);
        Result[VAt].Shape := VLine.Field('shape');
        Result[VAt].RowsTotal := VLine.IntField('from_rows', 0);
        Result[VAt].Batches := VLine.IntField('from_batches', 0);
        Result[VAt].NextBatch := Cardinal(VLine.IntField('first_batch', 0));
        Result[VAt].Chain := VLine.Field('from_chain');
      end
      else if VLine.Word = PM_J_BATCH then
      begin
        Result[VAt].RowsTotal := VLine.IntField('rows_total', Result[VAt].RowsTotal);
        Inc(Result[VAt].Batches);
        Result[VAt].NextBatch := Cardinal(VLine.IntField('batch', 0) + 1);
        Result[VAt].Chain := VLine.Field('chain');
      end
      else
        Result[VAt].Done := True;
    end;
  finally
    VIndex.Free;
  end;
end;

{ ---- job folder ---- }

function JobDirOf(const pOutDir: string): string;
begin
  Result := TPath.Combine(pOutDir, PM_JOB_DIR);
end;

function PmLocateJob(const pDir: string; out pOutDir: string): Boolean;
var
  VDir: string;
begin
  VDir := ExcludeTrailingPathDelimiter(TPath.GetFullPath(pDir));
  if TFile.Exists(TPath.Combine(JobDirOf(VDir), PM_JOB_FILE)) then
  begin
    pOutDir := VDir;
    Exit(True);
  end;
  if SameText(TPath.GetFileName(VDir), PM_JOB_DIR) and TFile.Exists(TPath.Combine(VDir, PM_JOB_FILE)) then
  begin
    pOutDir := TPath.GetDirectoryName(VDir);
    Exit(True);
  end;
  pOutDir := VDir;
  Result := False;
end;

function PmReadJobFile(const pOutDir: string): TJSONObject;
var
  VValue: TJSONValue;
  VPath: string;
begin
  VPath := TPath.Combine(JobDirOf(pOutDir), PM_JOB_FILE);
  if not TFile.Exists(VPath) then
    raise EPipeModError.CreateCode(E_NOT_A_JOB, 'no ' + PM_JOB_DIR + '\' + PM_JOB_FILE + ' in ' + pOutDir);
  try
    VValue := TJSONObject.ParseJSONValue(TFile.ReadAllText(VPath, TEncoding.UTF8));
  except
    on E: Exception do
      Exception.RaiseOuterException(EPipeModError.CreateCode(E_NOT_A_JOB, Format('%s is not readable JSON (%s)', [VPath, PmAscii(E.Message)])));
  end;
  if (VValue is not TJSONObject) or (PmStr(TJSONObject(VValue), 'format') <> PM_JOB_FORMAT) then
  begin
    VValue.Free;
    raise EPipeModError.CreateCode(E_NOT_A_JOB, Format('%s is not a "%s" file', [VPath, PM_JOB_FORMAT]));
  end;
  Result := TJSONObject(VValue);
end;

function NewJobId: string;
begin
  Result := FormatDateTime('yyyymmdd-hhnnss', Now) + '-' + Copy(THashMD5.GetHashString(TGUID.NewGuid.ToString), 1,
    JOB_ID_HASH_CHARS);
end;

function PmDiscardExport(const pDir: string; out pMessage: string): Integer;
var
  VOut, VJobDir, VId, VName: string;
  VJob: TJSONObject;
  VLock: TPmJobLock;
  VOwned: Boolean;
  VForeign: TArray<string>;
begin
  if not PmLocateJob(pDir, VOut) then
  begin
    pMessage := Format('data: REFUSED %s: %s holds no %s\%s -- discard deletes only a folder a data job created',
      [E_NOT_A_JOB, pDir, PM_JOB_DIR, PM_JOB_FILE]);
    Exit(PM_JOB_EXIT_REFUSED);
  end;
  VJobDir := JobDirOf(VOut);
  try
    VLock := TPmJobLock.Create(VJobDir);
  except
    on E: EPipeModError do
    begin
      pMessage := 'data: REFUSED ' + E.Code + ': ' + E.Message;
      Exit(PM_JOB_EXIT_REFUSED);
    end;
  end;
  try
    try
      VJob := PmReadJobFile(VOut);
    except
      on E: EPipeModError do
      begin
        pMessage := 'data: REFUSED ' + E.Code + ': ' + E.Message;
        Exit(PM_JOB_EXIT_REFUSED);
      end;
    end;
    try
      VId := PmStr(VJob, 'id');
    finally
      VJob.Free;
    end;
    VOwned := False;
    for var VLine in TPmJournal.Load(TPath.Combine(VJobDir, PM_JOB_JOURNAL)) do
      if (VLine.Word = PM_J_CREATED) and (VLine.Field('job') = VId) and SameText(VLine.Field('out'), VOut) then
        VOwned := True;
    if not VOwned then
    begin
      pMessage := Format('data: REFUSED %s: the journal of %s has no CREATED line of job %s for this folder -- ' +
        'nothing deleted', [E_NOT_A_JOB, VOut, VId]);
      Exit(PM_JOB_EXIT_REFUSED);
    end;
    VForeign := nil;
    for var VEntry in TDirectory.GetFileSystemEntries(VOut) do
    begin
      VName := TPath.GetFileName(VEntry);
      if SameText(VName, PM_JOB_DIR) and TDirectory.Exists(VEntry) then
        Continue;
      if TFile.Exists(VEntry) and (SameText(VName, EXPORT_JSON) or SameText(TPath.GetExtension(VName), CSV_EXT)) then
        Continue;
      { --to excel: the workbook <leaf>.xlsx and its finish temp file (the parts live inside .dl-data-job\xlsx) }
      if TFile.Exists(VEntry) and (SameText(VEntry, XlsxWorkbookOf(VOut)) or
        SameText(VEntry, XlsxWorkbookOf(VOut) + TMP_EXT)) then
        Continue;
      VForeign := VForeign + [VName];
    end;
    if VForeign <> nil then
    begin
      pMessage := Format('data: REFUSED %s: %s holds entries a data export does not write (%s) -- nothing deleted',
        [E_NOT_A_JOB, VOut, string.Join(', ', VForeign)]);
      Exit(PM_JOB_EXIT_REFUSED);
    end;
  finally
    VLock.Free;
  end;
  TDirectory.Delete(VOut, True);
  pMessage := Format('data: DISCARDED %s (job %s)', [VOut, VId]);
  Result := PM_JOB_EXIT_OK;
end;

{ ---- TPmExportResult ---- }

function TPmExportResult.ToJson(const pKind: string): TJSONObject;
var
  VTables, VList: TJSONArray;
  VTable: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('verb', Verb);
  Result.AddPair('kind', pKind);
  Result.AddPair('out', OutDir);
  Result.AddPair('apply', TJSONBool.Create(Applied));
  if JobId <> '' then
  begin
    Result.AddPair('job_id', JobId);
    Result.AddPair('job_dir', JobDir);
  end;
  Result.AddPair('exit', TJSONNumber.Create(ExitCode));
  if Code <> '' then
  begin
    Result.AddPair('code', Code);
    Result.AddPair('refusal', Refusal);
  end;
  VTables := TJSONArray.Create;
  for var VItem in Tables do
  begin
    VTable := TJSONObject.Create;
    VTable.AddPair('table', VItem.Name);
    VTable.AddPair('status', VItem.Status);
    VTable.AddPair('columns', TJSONNumber.Create(VItem.Columns));
    VTable.AddPair('order_by', VItem.OrderBy);
    VTable.AddPair('source_rows', TJSONNumber.Create(VItem.SourceRows));
    VTable.AddPair('rows', TJSONNumber.Create(VItem.Rows));
    VTable.AddPair('batches', TJSONNumber.Create(VItem.Batches));
    VTable.AddPair('chain', VItem.Chain);
    if VItem.Note <> '' then
      VTable.AddPair('note', VItem.Note);
    if VItem.Sheet <> '' then
      VTable.AddPair('sheet', VItem.Sheet);
    VTables.AddElement(VTable);
  end;
  Result.AddPair('tables', VTables);
  if Finished <> '' then
    Result.AddPair('finished', Finished);
  VList := TJSONArray.Create;
  for var VItem in Modules do
    VList.Add(VItem);
  Result.AddPair('modules', VList);
  VList := TJSONArray.Create;
  for var VItem in Warnings do
    VList.Add(VItem);
  Result.AddPair('warnings', VList);
end;

{ ---- TPmExportJob ---- }

constructor TPmExportJob.Create(const pOptions: TPmExportOptions; const pLog: TPmLogProc);
begin
  inherited Create;
  FOpt := pOptions;
  if FOpt.BatchRows <= 0 then
    FOpt.BatchRows := PM_DEFAULT_BATCH_ROWS;
  FOpt.OutDir := ExcludeTrailingPathDelimiter(TPath.GetFullPath(FOpt.OutDir));
  FLog := pLog;
  FResult := Default(TPmExportResult);
  FResult.OutDir := FOpt.OutDir;
end;

destructor TPmExportJob.Destroy;
begin
  StopModules(False);
  FJournal.Free;
  FLock.Free;
  FLogFile.Free;
  inherited;
end;

procedure TPmExportJob.Log(const pLine: string);
begin
  TMonitor.Enter(Self);
  try
    if FLogFile <> nil then
    begin
      FLogFile.WriteLine(FormatDateTime(STAMP_FORMAT, Now) + ' ' + PmAscii(pLine));
      FLogFile.Flush;
    end;
    if Assigned(FLog) then
      FLog(pLine);
  finally
    TMonitor.Exit(Self);
  end;
end;

function TPmExportJob.LogProc: TPmLogProc;
begin
  Result :=
    procedure(const pLine: string)
    begin
      Log(pLine);
    end;
end;

function TPmExportJob.Job: TPipeModJob;
begin
  Result := Default(TPipeModJob);
  Result.Id := FJobId;
  if FJobDir <> '' then
    Result.TmpDir := TPath.Combine(FJobDir, PM_JOB_TMP);
end;

procedure TPmExportJob.Journal(const pWord, pDetail: string);
begin
  if FJournal <> nil then
    FJournal.Add(pWord, pDetail);
end;

procedure TPmExportJob.StartSource;
begin
  FSource := TPipeModClient.Create(FOpt.SourceExe, FOpt.Kind, FOpt.Timeouts, LogProc());
  FSource.Start;
  FSource.Connect(FOpt.Conn, False, Job);
  JournalModule(ROLE_SOURCE, FSource, FOpt.SourceExe);
end;

procedure TPmExportJob.JournalModule(const pRole: string; const pClient: TPipeModClient; const pExe: string);
begin
  FResult.Modules := FResult.Modules + ['role=' + pRole + ' ' + pClient.Detail];
  Journal(PM_J_MODULE, Format('role=%s kind=%s path=%s version=%s protocol=%d bitness=%d pid=%d', [pRole,
    JV(pClient.Kind), JV(pExe), JV(pClient.ModuleVersion), pClient.Protocol, pClient.Bitness, pClient.Process.Pid]));
end;

function TPmExportJob.SinkKind: string;
begin
  Result := if FOpt.SinkKind = '' then PM_SINK_KIND_CSV else FOpt.SinkKind;
end;

{ The csv sink writes TABLE.csv files into the output folder; the excel sink one NEW workbook <out>\<leaf>.xlsx, and
  it must list write-new and finish (a 2.3 excel module named in a manifest lists neither: E_CAP_MISSING). }
procedure TPmExportJob.StartSink;
var
  VConn: TJSONObject;
begin
  FSink := TPipeModClient.Create(FOpt.SinkExe, SinkKind, FOpt.Timeouts, LogProc());
  FSink.Start;
  if (SinkKind = PM_SINK_KIND_EXCEL) and not (PmHasCap(FSink.Caps, PM_CAP_WRITE_NEW) and PmHasCap(FSink.Caps,
    PM_CAP_FINISH)) then
    raise EPipeModError.CreateCode(E_CAP_MISSING, Format('the excel module %s does not list the capabilities %s and ' +
      '%s (an older module): data export --to excel needs the module of this engine', [FOpt.SinkExe,
      PM_CAP_WRITE_NEW, PM_CAP_FINISH]));
  VConn := TJSONObject.Create;
  try
    if SinkKind = PM_SINK_KIND_EXCEL then
      VConn.AddPair(KEY_CONN_FILE, XlsxWorkbookOf(FOpt.OutDir))
    else
      VConn.AddPair(KEY_CONN_DIRECTORY, FOpt.OutDir);
    FSink.Connect(VConn, True, Job);
  finally
    VConn.Free;
  end;
  JournalModule(ROLE_SINK, FSink, FOpt.SinkExe);
end;

{ --to excel, known before anything is written (6.1): the sheet name of each table, and the refusals a sheet cannot
  hold -- a bytes / blob column (E_TYPE_UNSUPPORTED), more than 16 384 columns or more than 1 048 575 rows when the
  source count is exact (E_LIMIT). False when a table is refused. }
function TPmExportJob.PlanSink(const pInfos: TArray<TPipeModTableInfo>): Boolean;
var
  VNames: TArray<string>;
  VSheets: TArray<string>;
  VBad: string;
begin
  Result := True;
  if SinkKind <> PM_SINK_KIND_EXCEL then
    Exit;
  VNames := nil;
  for var VTable in FResult.Tables do
    VNames := VNames + [VTable.Name];
  VSheets := XlsxSheetNames(VNames);
  for var i := 0 to High(FResult.Tables) do
  begin
    FResult.Tables[i].Sheet := VSheets[i];
    if FResult.Tables[i].Status = 'refused' then
    begin
      Result := False;
      Continue;
    end;
    VBad := '';
    for var VColumn in pInfos[i].Columns do
      if VColumn.Wire in [pwBytes, pwBlob] then
        VBad := VBad + (if VBad <> '' then ', ' else '') + VColumn.Name + ' (' + PmWireName(VColumn.Wire) + ')';
    if VBad <> '' then
      FResult.Tables[i].Note := E_TYPE_UNSUPPORTED + ': a sheet holds no binary: ' + PmAscii(VBad)
    else if Length(pInfos[i].Columns) > XLSX_MAX_COLUMNS then
      FResult.Tables[i].Note := Format('%s: %d columns, a sheet holds at most %d', [E_LIMIT,
        Length(pInfos[i].Columns), XLSX_MAX_COLUMNS])
    else if FResult.Tables[i].SourceRows > XLSX_MAX_DATA_ROWS then
      FResult.Tables[i].Note := Format('%s: %d rows, a sheet holds at most %d data rows', [E_LIMIT,
        FResult.Tables[i].SourceRows, XLSX_MAX_DATA_ROWS])
    else
      Continue;
    FResult.Tables[i].Status := 'refused';
    Result := False;
  end;
end;

{ After the last table of a sink with cap finish (excel): the module builds its target from the committed parts;
  idempotent, so a resume whose tables are all done sends only this. }
procedure TPmExportJob.FinishSink;
var
  VDone: TPipeModFinishInfo;
begin
  if not FSink.HasCap(PM_CAP_FINISH) then
    Exit;
  VDone := FSink.Finish;
  FResult.Finished := Format('file=%s bytes=%d sha256=%s', [JV(VDone.FileName), VDone.Bytes, JV(VDone.Sha256)]);
  Journal(PM_J_FINISHED, FResult.Finished);
end;

procedure TPmExportJob.StopModules(pCancel: Boolean);
var
  VClients: TArray<TPipeModClient>;
begin
  VClients := [FSource, FSink];
  for var VClient in VClients do
    if VClient <> nil then
    begin
      if pCancel then
        VClient.Cancel;
      VClient.Close;
    end;
  for var VClient in VClients do
    VClient.Free;
  FSource := nil;
  FSink := nil;
end;

function ShapeOf(const pInfo: TPipeModTableInfo): string;
var
  VText: string;
begin
  VText := '';
  for var VColumn in pInfo.Columns do
    VText := VText + VColumn.Name + ':' + PmWireName(VColumn.Wire) + ';';
  Result := Copy(THashSHA2.GetHashString(VText), 1, SHAPE_HASH_CHARS);
end;

function TPmExportJob.Plan(out pInfos: TArray<TPipeModTableInfo>): Boolean;
var
  VListed: TArray<TPipeModTable>;
  VNames: TArray<string>;
  VFound: Boolean;
  VTable: TPmExportTable;
  VInfo: TPipeModTableInfo;
  VBad: string;
begin
  pInfos := nil;
  VListed := FSource.ListTables;
  VNames := nil;
  if FOpt.Tables = nil then
    for var VItem in VListed do
      VNames := VNames + [VItem.Name]
  else
    for var VWanted in FOpt.Tables do
    begin
      VFound := False;
      for var VItem in VListed do
        if SameText(VItem.Name, VWanted) then
        begin
          VNames := VNames + [VItem.Name];
          VFound := True;
          Break;
        end;
      if not VFound then
        raise EPipeModError.CreateCode(E_TABLE, Format('the %s source has no table %s', [FOpt.Kind,
          PmAscii(VWanted)])).At(VWanted, '', -1, -1);
    end;
  Result := True;
  for var VName in VNames do
  begin
    VTable := Default(TPmExportTable);
    VTable.Name := VName;
    VTable.Status := 'planned';
    VInfo := FSource.Describe(VName);
    VTable.Columns := Length(VInfo.Columns);
    VTable.OrderBy := if PmHasCap(FSource.Caps, PM_CAP_ORDER_BY) then string.Join(',', VInfo.Key) else '';
    VBad := '';
    for var VColumn in VInfo.Columns do
      if VColumn.Wire = pwUnsupported then
        VBad := VBad + (if VBad <> '' then ', ' else '') + VColumn.Name + ' (' + VColumn.Native + ')';
    if VBad <> '' then
    begin
      VTable.Status := 'refused';
      VTable.Note := E_TYPE_UNSUPPORTED + ': no wire type for ' + PmAscii(VBad);
      Result := False;
    end
    else
      VTable.SourceRows := FSource.Count(VName);
    FResult.Tables := FResult.Tables + [VTable];
    pInfos := pInfos + [VInfo];
  end;
end;

procedure TPmExportJob.Refuse(const E: EPipeModError; const pKind: string);
begin
  FResult.ExitCode := PM_JOB_EXIT_REFUSED;
  FResult.Code := E.Code;
  FResult.Refusal := PmRefusedLine(pKind, E);
end;

procedure TPmExportJob.OpenJobFiles(pCreate: Boolean);
var
  VLogPath: string;
begin
  FJobDir := JobDirOf(FOpt.OutDir);
  if pCreate then
  begin
    CreateFolderIfMissing(FJobDir);
    CreateFolderIfMissing(TPath.Combine(FJobDir, PM_JOB_TMP));
  end;
  FLock := TPmJobLock.Create(FJobDir);
  VLogPath := TPath.Combine(FJobDir, PM_JOB_LOG);
  FLogFile := TStreamWriter.Create(TFileStream.Create(VLogPath, (if TFile.Exists(VLogPath) then fmOpenReadWrite
    else fmCreate) or fmShareDenyWrite), TEncoding.ASCII);
  FLogFile.OwnStream;
  FLogFile.BaseStream.Seek(0, soEnd);
  FJournal := TPmJournal.Create(TPath.Combine(FJobDir, PM_JOB_JOURNAL));
end;

procedure TPmExportJob.WriteJobFile(const pStatus: string);
var
  VJob: TJSONObject;
  VTables: TJSONArray;
  VNew: string;
begin
  VJob := TJSONObject.Create;
  try
    VJob.AddPair('format', PM_JOB_FORMAT);
    VJob.AddPair('id', FJobId);
    VJob.AddPair('verb', 'export');
    VJob.AddPair('kind', FOpt.Kind);
    VJob.AddPair('sink_kind', SinkKind);
    VJob.AddPair('conn_file', FOpt.ConnFile);
    VJob.AddPair('conn_env', FOpt.ConnEnv);
    VJob.AddPair('out', FOpt.OutDir);
    VTables := TJSONArray.Create;
    for var VTable in FResult.Tables do
      VTables.Add(VTable.Name);
    VJob.AddPair('tables', VTables);
    VJob.AddPair('batch_rows', TJSONNumber.Create(FOpt.BatchRows));
    VJob.AddPair('timeouts', FOpt.Timeouts.ToText);
    VJob.AddPair('engine', DRAGLINT_VERSION);
    VJob.AddPair('status', pStatus);
    VNew := TPath.Combine(FJobDir, JOB_FILE_NEW);
    TFile.WriteAllBytes(VNew, TEncoding.UTF8.GetBytes(VJob.Format));
    if not MoveFileEx(PChar(VNew), PChar(TPath.Combine(FJobDir, PM_JOB_FILE)), MOVEFILE_REPLACE_EXISTING or
      MOVEFILE_WRITE_THROUGH) then
      RaiseLastOSError;
  finally
    VJob.Free;
  end;
end;

procedure TPmExportJob.BeginTable(var pTable: TPmExportTable; const pInfo: TPipeModTableInfo);
begin
  pTable.SourceRows := FSource.Count(pTable.Name);
  Journal(PM_J_TABLE_BEGIN, Format('table=%s source_rows=%d columns=%d order_by=%s shape=%s', [JV(pTable.Name),
    pTable.SourceRows, Length(pInfo.Columns), JV(pTable.OrderBy), ShapeOf(pInfo)]));
end;

procedure TPmExportJob.CopyTable(var pTable: TPmExportTable; const pInfo: TPipeModTableInfo; pSkipRows,
  pBatchesBefore: Int64; pFirstBatch: Cardinal; const pChain: string);
var
  VRead: TPipeModRead;
  VWrite: TPipeModWrite;
  VReadId: Int64;
  VFrame: TPipeModFrame;
  VMsg: TJSONObject;
  VChain: TPipeModChain;
  VPending: Boolean;
  VExpected, VBatchNo, VBatchRows: Cardinal;
  VRows, VBatches, VTotal: Int64;
  VTick, VStart: UInt64;
  VColumn: TPipeModReadColumn;

  procedure AckBatch(pTimeoutMs: Cardinal);
  var
    VAck: TPipeModFrame;
    VReply: TJSONObject;
  begin
    VAck := FSink.NextFrame(pTimeoutMs, Format('the ack of batch %d of %s', [VExpected, pTable.Name]));
    if VAck.Kind <> PM_FRAME_CONTROL then
      raise EPipeModError.CreateCode(E_PROTOCOL, 'the sink sent a data frame instead of an ack').At(pTable.Name, '',
        VExpected, -1);
    VReply := PmParseMessage(VAck.Payload);
    try
      if (PmMessageName(VReply) <> PM_T_ACK) or (PmInt(VReply, 'batch', -1) <> VExpected) then
        raise EPipeModError.CreateCode(E_PROTOCOL, Format('the sink answered %s (batch %d) where the ack of batch %d ' +
          'was expected', [PmAscii(PmMessageName(VReply)), PmInt(VReply, 'batch', -1), VExpected])).At(pTable.Name,
          '', VExpected, -1);
    finally
      VReply.Free;
    end;
    VChain.EndBatch;
    Inc(VRows, VBatchRows);
    Inc(VBatches);
    Inc(VTotal, VBatchRows);
    Journal(PM_J_BATCH, Format('table=%s batch=%d rows=%d rows_total=%d chain=%s', [JV(pTable.Name), VExpected,
      VBatchRows, VTotal, VChain.Hex]));
    Inc(VExpected);
    VPending := False;
    pTable.Rows := VTotal;
    pTable.Batches := pBatchesBefore + VBatches;
    pTable.Chain := VChain.Hex;
  end;

begin
  VRead := PmDefaultRead(pTable.Name);
  VRead.BatchRows := FOpt.BatchRows;
  for var VSource in pInfo.Columns do
  begin
    VColumn.Name := VSource.Name;
    VColumn.Expr := '';
    VRead.Columns := VRead.Columns + [VColumn];
  end;
  if PmHasCap(FSource.Caps, PM_CAP_ORDER_BY) then
    VRead.OrderBy := pInfo.Key;
  VRead.SkipRows := pSkipRows;
  VRead.FirstBatch := pFirstBatch;
  VRead.Chain := pChain;
  VReadId := FSource.Post(PmReadToJson(VRead, -1));
  VFrame := FSource.NextFrame(FOpt.Timeouts.FirstFrame, 'read-begin of ' + pTable.Name);
  if VFrame.Kind <> PM_FRAME_CONTROL then
    raise EPipeModError.CreateCode(E_PROTOCOL, 'the source sent rows before read-begin').At(pTable.Name, '', -1, -1);
  VMsg := PmParseMessage(VFrame.Payload);
  try
    if (PmMessageName(VMsg) <> PM_T_READ_BEGIN) or (PmMessageId(VMsg) <> VReadId) then
      raise EPipeModError.CreateCode(E_PROTOCOL, Format('the source answered %s where read-begin was expected',
        [PmAscii(PmMessageName(VMsg))])).At(pTable.Name, '', -1, -1);
    VWrite := Default(TPipeModWrite);
    VWrite.Table := pTable.Name;
    VWrite.Columns := PmColumnsFromJson(VMsg, 'columns');
  finally
    VMsg.Free;
  end;
  VWrite.IdentityAlways := False;
  VWrite.FirstBatch := pFirstBatch;
  VWrite.Chain := pChain;
  FSink.Request(PmWriteToJson(VWrite, -1), PM_T_WRITE_READY, FOpt.Timeouts.FirstFrame).Free;
  VChain := if pChain <> '' then TPipeModChain.FromHex(pChain) else TPipeModChain.Create(pTable.Name);
  try
    VPending := False;
    VExpected := pFirstBatch;
    VBatchRows := 0;
    VRows := 0;
    VBatches := 0;
    VTotal := pSkipRows;
    pTable.Rows := VTotal;
    pTable.Batches := pBatchesBefore;
    pTable.Chain := VChain.Hex;
    VStart := GetTickCount64;
    VTick := VStart;
    repeat
      try
        VFrame := FSource.NextFrame(FOpt.Timeouts.Frame, 'the next batch of ' + pTable.Name);
      except
        on EPipeModError do
        begin
          { the source failed after a whole batch went out: the sink may still commit it -- journal it if it
            acknowledges within the close timeout, so a resume continues after it instead of restarting }
          if VPending then
            try
              AckBatch(FOpt.Timeouts.Close);
            except
              on E: EPipeModError do
                Log(Format('data: %s: batch %d was not acknowledged after the source failed (%s)', [pTable.Name,
                  VExpected, E.Code]));
            end;
          raise;
        end;
      end;
      if PmCancelRequested then
      begin
        if VPending then
          AckBatch(FOpt.Timeouts.Ack);
        raise EPipeModError.CreateCode(E_CANCELLED, Format('cancelled after %d row(s)', [VTotal])).At(pTable.Name, '',
          Int64(VExpected) - 1, -1);
      end;
      case VFrame.Kind of
        PM_FRAME_ROWS:
          begin
            if VPending then
              AckBatch(FOpt.Timeouts.Ack);
            if Length(VFrame.Payload) < PM_ROWS_HEADER then
              raise EPipeModError.CreateCode(E_PROTOCOL, 'a row batch shorter than its header').At(pTable.Name, '',
                VExpected, -1);
            Move(VFrame.Payload[0], VBatchNo, SizeOf(VBatchNo));
            Move(VFrame.Payload[SizeOf(VBatchNo)], VBatchRows, SizeOf(VBatchRows));
            if VBatchNo <> VExpected then
              raise EPipeModError.CreateCode(E_PROTOCOL, Format('the source sent batch %d, expected %d', [VBatchNo,
                VExpected])).At(pTable.Name, '', VBatchNo, -1);
            VChain.AddRows(VFrame.Payload);
            FSink.SendFrame(PM_FRAME_ROWS, VFrame.Payload);
            VPending := True;
          end;
        PM_FRAME_BLOB:
          begin
            if not VPending then
              raise EPipeModError.CreateCode(E_PROTOCOL, 'a blob chunk outside a batch').At(pTable.Name, '', VExpected,
                -1);
            VChain.AddBlob(VFrame.Payload);
            FSink.SendFrame(PM_FRAME_BLOB, VFrame.Payload);
          end;
      else
        VMsg := PmParseMessage(VFrame.Payload);
        try
          if (PmMessageName(VMsg) <> PM_T_READ_END) or (PmMessageId(VMsg) <> VReadId) then
            raise EPipeModError.CreateCode(E_PROTOCOL, Format('the source answered %s inside a read',
              [PmAscii(PmMessageName(VMsg))])).At(pTable.Name, '', -1, -1);
          if VPending then
            AckBatch(FOpt.Timeouts.Ack);
          if (PmInt(VMsg, 'rows', -1) <> VRows) or not SameText(PmStr(VMsg, 'chain'), VChain.Hex) then
            raise EPipeModError.CreateCode(E_CHECKSUM, Format('the source read %d row(s), chain %s; the host relayed ' +
              '%d, chain %s', [PmInt(VMsg, 'rows', -1), PmAscii(PmStr(VMsg, 'chain')), VRows, VChain.Hex])).At(
              pTable.Name, '', -1, -1);
        finally
          VMsg.Free;
        end;
        Break;
      end;
      if GetTickCount64 - VTick >= PROGRESS_MS then
      begin
        VTick := GetTickCount64;
        Log(Format('data: %s %d / %d rows, %d rows/s', [pTable.Name, VTotal, pTable.SourceRows,
          (VRows * MS_PER_SECOND) div Int64(Max(UInt64(1), VTick - VStart))]));
      end;
    until False;
    VMsg := PmMessage(PM_T_WRITE_END);
    VMsg.AddPair('rows', TJSONNumber.Create(VRows));
    VMsg.AddPair('batches', TJSONNumber.Create(VBatches));
    VMsg.AddPair('chain', VChain.Hex);
    VMsg := FSink.Request(VMsg, PM_T_WRITE_DONE, FOpt.Timeouts.Done);
    try
      if PmInt(VMsg, 'rows', -1) <> VRows then
        raise EPipeModError.CreateCode(E_CHECKSUM, Format('the sink wrote %d row(s), the host sent %d',
          [PmInt(VMsg, 'rows', -1), VRows])).At(pTable.Name, '', -1, -1);
    finally
      VMsg.Free;
    end;
    if (pTable.SourceRows >= 0) and (VTotal <> pTable.SourceRows) then
      raise EPipeModError.CreateCode(E_CHECKSUM, Format('the source counted %d row(s), %d were exported',
        [pTable.SourceRows, VTotal])).At(pTable.Name, '', -1, -1);
    Journal(PM_J_TABLE_DONE, Format('table=%s rows=%d batches=%d chain=%s', [JV(pTable.Name), VTotal,
      pBatchesBefore + VBatches, VChain.Hex]));
    pTable.Status := if pSkipRows > 0 then 'resumed' else (if pTable.Status = 'restarted' then 'restarted' else 'done');
  finally
    VChain.Free;
  end;
end;

function TPmExportJob.SinkRows(const pTable: string): Int64;
begin
  try
    Result := FSink.Count(pTable);
  except
    on E: EPipeModError do
      if E.Code = E_NO_TABLE then
        Result := 0 { begun, nothing reached the sink yet }
      else
        raise;
  end;
end;

function TPmExportJob.Finish: TPmExportResult;
var
  VClients: TArray<TPipeModClient>;
begin
  VClients := [FSource, FSink];
  for var VClient in VClients do
    if VClient <> nil then
      for var VWarning in VClient.Warnings do
        FResult.Warnings := FResult.Warnings + [VClient.Kind + ': ' + VWarning];
  if (FResult.ExitCode = PM_JOB_EXIT_OK) and (FResult.Warnings <> nil) then
    FResult.ExitCode := PM_JOB_EXIT_WARNINGS;
  FResult.JobId := FJobId;
  FResult.JobDir := FJobDir;
  Result := FResult;
end;

function TPmExportJob.Run: TPmExportResult;
var
  VInfos: TArray<TPipeModTableInfo>;
  VTable: string;
  VRows: Int64;
  VCode: string;
  VPlanned, VSinkFits: Boolean;

  { the code of the first sink refusal of the plan (its note starts with it) }
  function RefusedCode: string;
  begin
    Result := E_LIMIT;
    for var VItem in FResult.Tables do
      if (VItem.Status = 'refused') and VItem.Note.StartsWith(E_TYPE_UNSUPPORTED) then
        Exit(E_TYPE_UNSUPPORTED);
  end;

begin
  FResult.Verb := 'export';
  FResult.Applied := False;
  VTable := '';
  try
    if TDirectory.Exists(FOpt.OutDir) and not TDirectory.IsEmpty(FOpt.OutDir) then
      raise EPipeModError.CreateCode(E_TARGET_NOT_NEW, Format('%s exists and is not empty: data export writes only ' +
        'a NEW folder (an interrupted export: data resume --job-dir; a finished one: data discard --job-dir)',
        [FOpt.OutDir]));
    StartSource;
    VPlanned := Plan(VInfos);
    VSinkFits := PlanSink(VInfos);
    if not VPlanned then
      raise EPipeModError.CreateCode(E_TYPE_UNSUPPORTED, 'a table has a column without a wire type (see the plan); ' +
        'nothing was written');
    if not VSinkFits then
      raise EPipeModError.CreateCode(RefusedCode, 'a table cannot become a sheet (see the plan); nothing was written');
    StopModules(False);
    if not FOpt.Apply then
      Exit(Finish);
    { the plan session had no job: the run's source session gets the job id and its tmp_dir (S10) }
    FJobId := NewJobId;
    CreateFolderIfMissing(FOpt.OutDir);
    OpenJobFiles(True);
    Journal(PM_J_CREATED, Format('job=%s out=%s kind=%s engine=%s', [JV(FJobId), JV(FOpt.OutDir), JV(FOpt.Kind),
      JV(DRAGLINT_VERSION)]));
    WriteJobFile(STATUS_RUNNING);
    FResult.Applied := True;
    FResult.Modules := nil;
    StartSource;
    StartSink;
    for var i := 0 to High(FResult.Tables) do
    begin
      VTable := FResult.Tables[i].Name;
      BeginTable(FResult.Tables[i], VInfos[i]);
      CopyTable(FResult.Tables[i], VInfos[i], 0, 0, 0, '');
    end;
    VTable := '';
    FinishSink;
    VRows := 0;
    for var VItem in FResult.Tables do
      Inc(VRows, VItem.Rows);
    Journal(PM_J_EXPORTED, Format('tables=%d rows=%d', [Length(FResult.Tables), VRows]));
    WriteJobFile(STATUS_DONE);
    StopModules(False);
  except
    on E: EPipeModError do
    begin
      Refuse(E, FOpt.Kind);
      VCode := E.Code;
      for var i := 0 to High(FResult.Tables) do
        if (VTable <> '') and (FResult.Tables[i].Name = VTable) then
        begin
          FResult.Tables[i].Status := if VCode = E_CANCELLED then 'cancelled' else 'failed';
          FResult.Tables[i].Note := VCode + ': ' + E.Message;
          Journal((if VCode = E_CANCELLED then PM_J_CANCELLED else PM_J_FAILED), Format('table=%s rows_total=%d code=%s ' +
            'msg=%s', [JV(VTable), FResult.Tables[i].Rows, JV(VCode), JV(E.Message)]));
        end;
      if VTable = '' then
        Journal(PM_J_FAILED, Format('table=- rows_total=0 code=%s msg=%s', [JV(VCode), JV(E.Message)]));
      StopModules(True);
    end;
  end;
  Result := Finish;
end;

function TPmExportJob.Resume(const pOutDir: string): TPmExportResult;
var
  VJob: TJSONObject;
  VStates: TArray<TPmTableState>;
  VLines: TArray<TPmJournalLine>;
  VState: TPmTableState;
  VInfos: TArray<TPipeModTableInfo>;
  VTable, VCode, VReason: string;
  VNow, VHave, VRows: Int64;
  VDeterministic, VFound: Boolean;
begin
  FResult.Verb := 'resume';
  FResult.Applied := True;
  FOpt.OutDir := ExcludeTrailingPathDelimiter(TPath.GetFullPath(pOutDir));
  FResult.OutDir := FOpt.OutDir;
  VTable := '';
  try
    VJob := PmReadJobFile(FOpt.OutDir);
    try
      FJobId := PmStr(VJob, 'id');
      FOpt.Tables := PmStrArray(VJob, 'tables');
    finally
      VJob.Free;
    end;
    OpenJobFiles(False);
    VLines := TPmJournal.Load(TPath.Combine(FJobDir, PM_JOB_JOURNAL));
    VFound := False;
    for var VLine in VLines do
    begin
      if (VLine.Word = PM_J_CREATED) and (VLine.Field('job') = FJobId) then
        VFound := True;
      if VLine.Word = PM_J_EXPORTED then
        raise EPipeModError.CreateCode(E_NOT_A_JOB, 'nothing to resume: the journal says the export is complete');
    end;
    if not VFound then
      raise EPipeModError.CreateCode(E_NOT_A_JOB, Format('the journal has no CREATED line of job %s', [FJobId]));
    VStates := PmTableStates(VLines);
    StartSource;
    if not Plan(VInfos) then
      raise EPipeModError.CreateCode(E_TYPE_UNSUPPORTED, 'a table has a column without a wire type (see the plan)');
    PlanSink(VInfos); { sheet names for the report; a refused table never reached the sink }
    StartSink;
    for var i := 0 to High(FResult.Tables) do
    begin
      VTable := FResult.Tables[i].Name;
      VState := Default(TPmTableState);
      for var VItem in VStates do
        if VItem.Table = VTable then
          VState := VItem;
      if VState.Done then
      begin
        FResult.Tables[i].Status := 'skipped';
        FResult.Tables[i].Note := 'done before the interruption';
        FResult.Tables[i].Rows := VState.RowsTotal;
        FResult.Tables[i].Batches := VState.Batches;
        FResult.Tables[i].Chain := VState.Chain;
        Continue;
      end;
      if not VState.Begun then
      begin
        BeginTable(FResult.Tables[i], VInfos[i]);
        CopyTable(FResult.Tables[i], VInfos[i], 0, 0, 0, '');
        Continue;
      end;
      VNow := FResult.Tables[i].SourceRows;
      if (VNow <> VState.SourceRows) or (ShapeOf(VInfos[i]) <> VState.Shape) then
        raise EPipeModError.CreateCode(E_SOURCE_CHANGED, Format('source changed since the interrupted run -- discard ' +
          'the target and build again (rows %d then, %d now)', [VState.SourceRows, VNow])).At(VTable, '', -1, -1);
      VDeterministic := PmHasCap(FSource.Caps, PM_CAP_ORDER_BY) and (VInfos[i].Key <> nil);
      VHave := SinkRows(VTable);
      VReason := '';
      if VState.RowsTotal = 0 then
        VReason := 'no-batch-committed'
      else if not VDeterministic then
        VReason := 'no-deterministic-order'
      else if VHave <> VState.RowsTotal then
        VReason := Format('sink-holds-%d-journal-%d', [VHave, VState.RowsTotal]);
      if VReason = '' then
      begin
        Journal(PM_J_RESUMED, Format('table=%s from_rows=%d', [JV(VTable), VState.RowsTotal]));
        Journal(PM_J_TABLE_BEGIN, Format('table=%s source_rows=%d columns=%d order_by=%s shape=%s from_rows=%d ' +
          'from_batches=%d first_batch=%d from_chain=%s', [JV(VTable), VNow, Length(VInfos[i].Columns),
          JV(FResult.Tables[i].OrderBy), ShapeOf(VInfos[i]), VState.RowsTotal, VState.Batches, VState.NextBatch,
          JV(VState.Chain)]));
        CopyTable(FResult.Tables[i], VInfos[i], VState.RowsTotal, VState.Batches, VState.NextBatch, VState.Chain);
      end
      else
      begin
        if VHave <> 0 then
        begin
          if not PmHasCap(FSink.Caps, PM_CAP_TRUNCATE) then
            raise EPipeModError.CreateCode(E_UNSUPPORTED, Format('table %s must restart from row 0 (%s) but the sink ' +
              'cannot truncate', [VTable, VReason])).At(VTable, '', -1, -1);
          FSink.Truncate(VTable);
        end;
        Journal(PM_J_RESUMED, Format('table=%s restarted reason=%s', [JV(VTable), JV(VReason)]));
        FResult.Tables[i].Status := 'restarted';
        FResult.Tables[i].Note := VReason;
        BeginTable(FResult.Tables[i], VInfos[i]);
        CopyTable(FResult.Tables[i], VInfos[i], 0, 0, 0, '');
      end;
    end;
    VTable := '';
    FinishSink; { every table done: a sink with cap finish builds its target (again: it is idempotent) }
    VRows := 0;
    for var VItem in FResult.Tables do
      Inc(VRows, VItem.Rows);
    Journal(PM_J_EXPORTED, Format('tables=%d rows=%d', [Length(FResult.Tables), VRows]));
    WriteJobFile(STATUS_DONE);
    StopModules(False);
  except
    on E: EPipeModError do
    begin
      Refuse(E, FOpt.Kind);
      VCode := E.Code;
      VRows := 0;
      if VTable <> '' then
        for var i := 0 to High(FResult.Tables) do
          if FResult.Tables[i].Name = VTable then
          begin
            FResult.Tables[i].Status := if VCode = E_CANCELLED then 'cancelled' else 'failed';
            FResult.Tables[i].Note := VCode + ': ' + E.Message;
            VRows := FResult.Tables[i].Rows;
          end;
      Journal((if VCode = E_CANCELLED then PM_J_CANCELLED else PM_J_FAILED), Format('table=%s rows_total=%d code=%s msg=%s',
        [JV(VTable), VRows, JV(VCode), JV(E.Message)]));
      StopModules(True);
    end;
  end;
  Result := Finish;
end;

initialization
  GCtrlLock := TCriticalSection.Create;

finalization
  GCtrlLock.Free;

end.
