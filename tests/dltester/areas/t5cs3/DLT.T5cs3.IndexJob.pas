unit DLT.T5cs3.IndexJob;

/// <summary>Twin of tests\plugin\run_index_job.ps1 (IndexJobTests.dpr, linked in-process over src\delphi-plugin\DragLint.Plugin.IndexJob.pas and JobQueue.pas): the plugin reindex job -- command line, platform, quoting, coalesce key, the target and file fallback, the save action, one re-lint per reindex, and the index-busy result text.</summary>
/// <remarks>50 tests = the program's 50 checks. Pure functions, no process spawned. Category t5cs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T5cs3.Common;

type
  /// <summary>run_index_job.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs3')]
  TDLT5cs3IndexJobTest = class
  strict private
    FRec: TS3Rec;
  public
    /// <summary>Runs the ported program once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the program.</summary>
    /// <param name="pId">Check id (C01 ...).</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T5cs3IndexJobCheck(const pId: string);
  end;

implementation

uses
  DLT.T2c4.Common,
  System.SysUtils,
  System.StrUtils,
  DRagLint.Core.EngineHold,
  DragLint.Plugin.ProcRun,
  DragLint.Plugin.JobQueue,
  DRagLint.Core.Model,
  DRagLint.Core.JsonFile,
  DRagLint.Index.Manifest,
  DragLint.Plugin.IndexJob,
  DLT.Temp;

const
  CHECKS = 50;


procedure Check(const AName: string; ACond: Boolean; const ADetail: string = '');
begin
  S3Check(AName + (if ACond then '' else ' ' + ADetail), ACond);
end;

const
  EXE  = 'C:\Projects\Delphi-RAG-lint\third_party\dll-win64\drag-lint.exe';  // dl:ok hardcoded-absolute-path@c91b -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  PROJ = 'C:\Projects\DB\ORM3\CLIENT\Micronite2027.dproj';  // dl:ok hardcoded-absolute-path@f47c -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  DB   = 'C:\Projects\DB\ORM3\CLIENT\_D-RAG\Micronite2027.sqlite';  // dl:ok hardcoded-absolute-path@abbc -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts

procedure TestCmdLine;
var
  Cmd: string;
begin
  Cmd:= BuildProjectIndexCmdLine(EXE, PROJ, DB, 'Win32');

  { 1a POSITIVE CONTROL for 1b: without it, "no --rebuild" is equally true of
    an empty string, a misspelled verb, or a builder that returned nothing. }
  Check('1a it is an incremental project index',
        ContainsText(Cmd, ' index ') and ContainsText(Cmd, '--project') and
        ContainsText(Cmd, '--db'),
        Cmd);
  Check('1b and it is NOT a rebuild',
        not ContainsText(Cmd, '--rebuild'),
        'a save would re-parse the whole project AND stop the resident LSP: ' + Cmd);
  Check('1c the project file is the target, not the saved file',
        ContainsText(Cmd, '--project "' + PROJ + '"'), Cmd);
  Check('1d the db is passed explicitly',
        ContainsText(Cmd, '--db "' + DB + '"'), Cmd);
  Check('1e the platform is passed when known',
        ContainsText(Cmd, '--platform Win32'), Cmd);
end;

procedure TestPlatformOmitted;
var
  Cmd: string;
begin
  Cmd:= BuildProjectIndexCmdLine(EXE, PROJ, DB, '');
  Check('2a an unknown platform is left out entirely',
        not ContainsText(Cmd, '--platform'),
        'a bare --platform with nothing after it would swallow the next argument: ' + Cmd);
  Check('2b POSITIVE CONTROL: the rest of the command survives',
        ContainsText(Cmd, '--project') and ContainsText(Cmd, '--db'), Cmd);
end;

procedure TestQuoting;
var
  Cmd: string;
begin
  Cmd:= BuildProjectIndexCmdLine('C:\Program Files\dl\drag-lint.exe',  // dl:ok hardcoded-absolute-path@9345 -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
                                 'C:\My Projects\A B.dproj',  // dl:ok hardcoded-absolute-path@84f1 -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
                                 'C:\My Projects\_D-RAG\A B.sqlite', 'Win64');  // dl:ok hardcoded-absolute-path@446c -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('3 every path with a space is quoted',
        ContainsText(Cmd, '"C:\Program Files\dl\drag-lint.exe"') and
        ContainsText(Cmd, '"C:\My Projects\A B.dproj"') and
        ContainsText(Cmd, '"C:\My Projects\_D-RAG\A B.sqlite"'),
        Cmd);
end;

procedure TestCoalesceKey;
var
  A, B, C: string;
begin
  A:= ProjectIndexCoalesceKey(DB);
  B:= ProjectIndexCoalesceKey(UpperCase(DB));
  C:= ProjectIndexCoalesceKey('C:\other\_D-RAG\Other.sqlite');  // dl:ok hardcoded-absolute-path@6c13 -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts

  Check('4a the key names the database', ContainsText(A, LowerCase(DB)), A);
  { Save All fires AfterSave once per module; every one of them resolves to the
    same project DB, and Windows hands paths back in whatever case it likes. }
  Check('4b two saves in the same project collapse to ONE job', A = B,
        Format('[%s] vs [%s] -- a case difference would queue a second full reindex', [A, B]));
  Check('4c POSITIVE CONTROL: a different project does NOT collapse', A <> C,
        'every project would share one key and starve the others');
end;

procedure TestJob;
var
  Job: TDragLintJob;
begin
  Job:= BuildProjectIndexJob(EXE, PROJ, DB, 'Win32');
  try
    Check('5a the job carries the incremental command line',
          ContainsText(Job.CmdLine, '--project') and not ContainsText(Job.CmdLine, '--rebuild'),
          Job.CmdLine);
    Check('5b it coalesces on the database', Job.CoalesceKey = ProjectIndexCoalesceKey(DB),
          Job.CoalesceKey);
    Check('5c it has a bounded timeout', Job.TimeoutMs = INDEX_JOB_TIMEOUT_MS,
          Format('TimeoutMs=%d', [Job.TimeoutMs]));
    { A non-empty CoalesceKey is what the queue keys on; an empty one means
      every save is kept, which is the bug this whole unit exists to avoid. }
    Check('5d the key is non-empty', Job.CoalesceKey <> '', 'coalescing is off');
    Check('5e it is titled for the status bar', ContainsText(Job.Title, 'Micronite2027'),
          Job.Title);
    Check('5f it is not streaming -- no progress marquee on every save',
          not Job.Streaming);
  finally
    Job.Free;
  end;
end;

{ 2026-10-16: the save path paired the ACTIVE project with GLastProjectDb -- the
  last project OPENED -- and wrote Micronite2027's closure into
  Delphi13MigrationAssistant.sqlite for a whole session. The target DB is now
  the manifest's unique owner of the active project, or nothing at all. }
procedure TestReindexTarget;
const
  OTHER_DB = 'C:\Projects\Other\_D-RAG\Other.sqlite';  // dl:ok hardcoded-absolute-path@4c0d -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
var
  Got, Why: string;
begin
  Got:= ReindexTargetDb(PROJ, pdmUnique, DB, Why);
  { the local is Got, not Db: Delphi is case-insensitive, so a local named Db
    shadows the DB constant and 6a would compare a variable with itself. }
  Check('6a POSITIVE CONTROL: a unique owner is the target', Got = DB,
        Format('got [%s] why [%s]', [Got, Why]));
  Check('6b ... with no refusal reason', Why = '', Why);

  Got:= ReindexTargetDb(PROJ, pdmNone, OTHER_DB, Why);
  Check('6c no owner -> nothing is written, whatever DB is to hand', Got = '',
        'a reindex would land in a DB no section gives this project: ' + Got);
  Check('6d ... and the reason names the project', ContainsText(Why, PROJ), Why);

  Got:= ReindexTargetDb(PROJ, pdmAmbiguous, OTHER_DB, Why);
  Check('6e two claimants -> refuse, never choose', Got = '', Got);
  Check('6f ... and the reason says so', ContainsText(Why, 'two or more'), Why);

  Got:= ReindexTargetDb('', pdmUnique, DB, Why);
  Check('6g no active project -> nothing is written', Got = '', Got);
  Check('6h ... and the reason says so', ContainsText(Why, 'no active project'), Why);

  Got:= ReindexTargetDb(PROJ, pdmUnique, '', Why);
  Check('6i a unique match with a blank DB is still a refusal', Got = '', Got);
end;

{ F6 (deep review 2026-10-25): with no active project / no unique owner the
  save path fell back to a DETACHED `index <file> --db <db> --deep` spawned by
  CreateProcessW -- no hold, no coalescing, no exit code, and a fixed 1024-char
  command buffer. The fallback is now a queue job too; these pin its shape. }
procedure TestFileFallbackJob;
const
  UNIT_FILE = 'C:\Projects\DB\ORM3\CLIENT\uMain.pas';  // dl:ok hardcoded-absolute-path@3bc3 -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  OTHER_FILE = 'C:\Projects\DB\ORM3\CLIENT\uOther.pas';  // dl:ok hardcoded-absolute-path@e340 -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
var
  Job : TDragLintJob;
  Long: string;
begin
  Job:= BuildFileIndexJob(EXE, UNIT_FILE, DB);
  try
    Check('7a POSITIVE CONTROL: a save with no project DB still yields a job',
          Job <> nil);
    Check('7b it is a reindex job (GReindexDoneHook re-lints after it)',
          Job.Kind = jkReindex, Format('Kind=%d', [Ord(Job.Kind)]));
    Check('7c it indexes the SAVED FILE into the given DB, deep',
          ContainsText(Job.CmdLine, ' index "' + UNIT_FILE + '"') and
          ContainsText(Job.CmdLine, '--db "' + DB + '"') and
          ContainsText(Job.CmdLine, '--deep'), Job.CmdLine);
    Check('7d it is NOT a project or rebuild run',
          not ContainsText(Job.CmdLine, '--project') and
          not ContainsText(Job.CmdLine, '--rebuild'), Job.CmdLine);
    Check('7e it coalesces (non-empty key)', Job.CoalesceKey <> '', 'coalescing is off');
    Check('7f it has the bounded index timeout', Job.TimeoutMs = INDEX_JOB_TIMEOUT_MS,
          Format('TimeoutMs=%d', [Job.TimeoutMs]));
    Check('7g it names the file for the status bar', ContainsText(Job.Title, 'uMain'),
          Job.Title);
  finally
    Job.Free;
  end;

  { Per (DB, FILE): a re-save of the same unit collapses; two DIFFERENT units
    must not, or Save All would index only the last one and leave the rest stale. }
  Check('7h a re-save of the same file collapses (case-insensitive)',
        FileIndexCoalesceKey(DB, UNIT_FILE) = FileIndexCoalesceKey(UpperCase(DB), UpperCase(UNIT_FILE)));
  Check('7i POSITIVE CONTROL: a different file does NOT collapse',
        FileIndexCoalesceKey(DB, UNIT_FILE) <> FileIndexCoalesceKey(DB, OTHER_FILE));
  Check('7j it never collides with the project key for the same DB',
        FileIndexCoalesceKey(DB, UNIT_FILE) <> ProjectIndexCoalesceKey(DB));

  { The old spawn copied into array[0..1023] of WideChar; a long command line
    overflowed it. A queue job carries a plain string of any length. }
  Long:= 'C:\' + StringOfChar('x', 1500) + '\uLong.pas';  // dl:ok hardcoded-absolute-path@8710, large-magic-number@8710 -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Job:= BuildFileIndexJob(EXE, Long, DB);
  try
    Check('7k a >1024-char command line is carried whole',
          (Length(Job.CmdLine) > 1024) and ContainsText(Job.CmdLine, Long),  // dl:ok magic-literal@b0c1 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
          Format('len=%d', [Length(Job.CmdLine)]));
  finally
    Job.Free;
  end;
end;

{ 2026-10-25: AfterSave posted "reindexing..." to the Messages pane even when the
  per-file fallback was skipped (no manifest section covers the file), i.e. when
  nothing was started. The message now follows the decision. }
procedure TestSaveReindexAction;
begin
  Check('9a POSITIVE CONTROL: a queued project job -> project action',
        ChooseSaveReindex(True, '') = sraProject);
  Check('9b a queued job wins over a fallback DB',
        ChooseSaveReindex(True, DB) = sraProject);
  Check('9c no job, a covering DB -> per-file fallback',
        ChooseSaveReindex(False, DB) = sraFile);
  Check('9d no job and no covering DB -> nothing started',
        ChooseSaveReindex(False, '') = sraNone,
        'the Messages pane would claim a reindex that never ran');
  Check('9e only sraNone suppresses the message',
        (ChooseSaveReindex(False, '') = sraNone) and (ChooseSaveReindex(True, '') <> sraNone) and
        (ChooseSaveReindex(False, DB) <> sraNone));
end;

{ 2026-10-25: JobQueue calls GReindexDoneHook (-> RequestRelint) after EVERY jkReindex
  job. A job that also carries its own OnDone re-lint makes one reindex re-lint twice.
  The save job must be a jkReindex (so the hook fires) with NO OnDone of its own. }
procedure TestOneRelintPerReindex;
var
  Job: TDragLintJob;
begin
  Job:= BuildProjectIndexJob(EXE, PROJ, DB, 'Win32');
  try
    Check('8a the save job is a jkReindex, so GReindexDoneHook re-lints it',
          Job.Kind = jkReindex);
    Check('8b ... and carries no OnDone of its own (the hook is the one re-lint path)',
          not Assigned(Job.OnDone));
  finally
    Job.Free;
  end;
  Job:= TDragLintJob.Create;
  try
    Job.OnDone:= procedure(AExit: Integer; AOutput: string) begin end;
    Check('8c POSITIVE CONTROL: Assigned(OnDone) can be true on a job', Assigned(Job.OnDone));
  finally
    Job.Free;
  end;
end;

procedure TestIndexBusyResult;
const
  LOCK_MSG = 'ERROR: index: another index run is writing x.sqlite (its lock x.sqlite.indexing.lock is held). Wait.';
begin
  Check('9a exit 2 + lock refusal text -> "index busy ... the next save retries", not "failed" (148 XP3: nothing retries by itself)',
        ReindexResultText(2, LOCK_MSG) = 'reindex: index busy (another run), the next save retries');
  Check('9b the finishing-lock variant is busy too',
        ReindexResultText(2, 'ERROR: index: the lock file x is still being deleted -- another index run on y is just finishing') = 'reindex: index busy (another run), the next save retries');
  Check('9c POSITIVE CONTROL: exit 2 without the lock text is a failure',
        ReindexResultText(2, 'usage: index needs --project') = 'reindex: failed');
  Check('9d exit 0 is done', ReindexResultText(0, '') = 'reindex: done');
  Check('9e exit 3 keeps its code', ReindexResultText(3, LOCK_MSG) = 'reindex: failed (exit 3)');  // dl:ok magic-literal@6553 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
end;


/// <summary>The main block of IndexJobTests.dpr.</summary>
procedure RunProgram;
begin
  TestCmdLine;
  TestPlatformOmitted;
  TestQuoting;
  TestCoalesceKey;
  TestJob;
  TestReindexTarget;
  TestFileFallbackJob;
  TestSaveReindexAction;
  TestOneRelintPerReindex;
  TestIndexBusyResult;
end;

procedure TDLT5cs3IndexJobTest.SetupFixture;
begin
  FRec:= TS3Rec.Create(CHECKS);
  GS3Temp:= TDLTemp.NewTestDir('TDLT5cs3IndexJobTest', 'program');
  GS3Rec:= FRec;
  try
    RunProgram;
  finally
    GS3Rec:= nil;
  end;
end;

procedure TDLT5cs3IndexJobTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs3IndexJobTest.T5cs3IndexJobCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T5cs3IndexJobCheck', S3Ids(CHECKS));
  TDUnitX.RegisterTestFixture(TDLT5cs3IndexJobTest);

end.