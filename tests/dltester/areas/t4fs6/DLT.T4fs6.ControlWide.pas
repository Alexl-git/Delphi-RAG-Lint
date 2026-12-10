unit DLT.T4fs6.ControlWide;

/// <summary>The W, W-P and ST sections of run_control_channel_guard.ps1 (DEC-13), the part of its twin DLT.T4fs6.ControlChannelGuard that needs no lsp
/// engine: W - `index` and `lint-all` open the control channel and `drag-lint shutdown` stops them BETWEEN files, cleanly and resumably (exit code 4,
/// no sidecar, integrity_check ok, the same index command resumes); W-P - the positive control, an unasked slowed index completes with exit 0; ST -
/// build\stage-engine.ps1 stops a holder through the channel (nothing killed) and an engine with no channel is the last-resort kill; ST3 - the installer
/// script stops the old engine through the channel from PrepareToInstall.</summary>
/// <remarks>Every engine is a private-engine child with live stdio in its own job (TT4fPipe; Free kills it), drained while the test waits so a full 64 KB
/// pipe cannot stall it. The test seams DRAGLINT_TEST_INDEX_FILE_DELAY_MS / DRAGLINT_TEST_LINT_FILE_DELAY_MS slow the walks. The stager is spawned as
/// pwsh -File build\stage-engine.ps1 with -StandDownDb naming this run's own database, so the owner's real engines are never stood down. Not
/// thread-safe.</remarks>

interface

uses
  DLT.T2c4.Common;

type
  /// <summary>The W / W-P / ST sections.</summary>
  TS6Wide = class
  public
    /// <summary>Check ids of the three sections, in runner order.</summary>
    /// <returns>The ids.</returns>
    class function Ids: TArray<string>;
    /// <summary>Runs W, W-P and ST and records every check.</summary>
    /// <param name="pRec">The recorder of the control-channel twin.</param>
    /// <param name="pWork">The twin's scratch folder.</param>
    /// <param name="pPristine">The populated pristine database of the twin's fixture (ST2 copies it).</param>
    class procedure Run(pRec: TC4Rec; const pWork, pPristine: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Hash,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Paths,
  DLT.T4f.Common,
  DLT.T4fs2.Common,
  DLT.T4fs4.Common,
  DLT.T4fs6.Common,
  DLT.T4fs8.Common;

const
  ID_W1A = 'W1a index engine announces a control pipe (the gate widened beyond lsp/cycles)';
  ID_W1B = 'W1b index is mid-walk when asked (not finished)';
  ID_W1D1 = 'W1d 1.39.1: the listing labels the index engine index, not lsp';
  ID_W1C = 'W1c shutdown verb exits 0 and reports the index engine exiting';
  ID_W1D2 = 'W1d index process exited by itself with the stand-down code 4 (not killed)';
  ID_W1E = 'W1e no -wal / -shm left behind';
  ID_W1F = 'W1f database integrity_check ok';
  ID_W1G = 'W1g stopped part-way: some files committed, not all';
  ID_W1H = 'W1h the same command resumes and exits 0';
  ID_W1I = 'W1i resumed index holds every file';
  ID_W1J = 'W1j integrity_check ok after the resume';
  ID_W2A = 'W2a lint-all announces a control pipe';
  ID_W2B = 'W2b shutdown verb reports the lint-all engine exiting';
  ID_W2C = 'W2c lint-all exited with the stand-down code 4';
  ID_W2D = 'W2d stderr says PARTIAL';
  ID_W2E = 'W2e database untouched by lint-all (integrity ok, no sidecar)';
  ID_WP1 = 'W-P1 an unasked index completes, exit 0, every file present';
  ID_WP2 = 'W-P2 the pipe is gone with the process';
  ID_ST1A = 'ST1a an index run holds the target image';
  ID_ST1B = 'ST1b stager exits 0 (staged) instead of REFUSING to stage over an index run';
  ID_ST1C = 'ST1c the index run stood down through the channel (exit 4), it was not killed';
  ID_ST1D = 'ST1d the stager reports nothing was killed';
  ID_ST1E = 'ST1e the target is the fresh build';
  ID_ST1F = 'ST1f the interrupted index left a consistent database, no sidecar';
  ID_ST2A = 'ST2a a serve engine (no channel) holds the target image';
  ID_ST2B = 'ST2b LAST RESORT: with no channel to ask, the holder is stopped and staging succeeds';
  ID_ST2C = 'ST2c the serve engine is gone and the target is the fresh build';
  ID_ST3 = 'ST3 the installer stops the old engine through the channel before installing (StopRunningEngines called from PrepareToInstall)';
  BIG_FILES = 60;
  WAIT_SCALE = 3;
  SLICE_MS = 40;
  DRAIN_MS = 20;
  VERB_MS = 120000;
  START_MS = 15000;
  LEAF_LINT_MS = 20000;
  WALK_MS = 20000;
  EXIT_MS = 30000;
  NOTE_MS = 5000;
  PLAIN_DONE_MS = 120000;
  SERVE_SETTLE_MS = 1500;
  STAGER_MS = 600000;
  SLOW_INDEX_MS = '200';
  FAST_INDEX_MS = '20';
  SLOW_LINT_MS = '300';
  STAND_DOWN_CODE = 4;

type
  /// <summary>One engine child: its pipe, its pid and the pipe name it announced.</summary>
  TWideEng = class
  public
    Pipe: TT4fPipe;
    Pid: Cardinal;
    Leaf: string;
    destructor Destroy; override;
  end;

  /// <summary>The run state of the three sections.</summary>
  TWide = class
  strict private
    FRec: TC4Rec;
    FWork: string;
    FPristine: string;
    FBig: string;
    FEngs: TArray<TWideEng>;
    function Start(const pExe: string; const pArgs: array of string; const pEnvName, pEnvVal: string): TWideEng;
    procedure Drain;
    function WaitUntil(const pPred: TFunc<Boolean>; pMs: Integer): Boolean;
    function ErrHas(pE: TWideEng; const pRx: string; pMs: Integer): Boolean;
    function Exited(pE: TWideEng; pMs: Integer): Boolean;
    function LeafOf(pE: TWideEng; pMs: Integer): string;
    function Verb(const pArgs: array of string): TS6Verb;
    function Stager(const pTarget, pDb: string; out pExit: Integer): string;
    function MakeTarget(const pName: string): string;
    procedure WideSection;
    procedure PositiveControl(const pLeafW1: string);
    procedure StageSection;
  public
    constructor Create(pRec: TC4Rec; const pWork, pPristine: string);
    destructor Destroy; override;
    procedure Go;
  end;

destructor TWideEng.Destroy;
begin
  Pipe.Kill;
  Pipe.Free;
  inherited Destroy;
end;

function Md5Of(const pPath: string): string;
begin
  var S: TFileStream:= TFileStream.Create(pPath, fmOpenRead or fmShareDenyNone);
  try
    Result:= THashMD5.GetHashString(S);
  finally
    S.Free;
  end;
end;

function SidecarsOf(const pDb: string): string;
begin
  Result:= '';
  for var S: string in ['-wal', '-shm'] do
    if TFile.Exists(pDb + S) then
      Result:= Result + (if Result = '' then '' else ',') + S;
end;

function PipeThere(const pLeaf: string): Boolean;
begin
  Result:= WaitNamedPipe(PChar('\\.\pipe\' + pLeaf), 0);
  if not Result then
    Result:= GetLastError = ERROR_PIPE_BUSY;
end;

function PwshPath: string;
begin
  Result:= FileSearch('pwsh.exe', GetEnvironmentVariable('PATH'));
  if Result = '' then
    Result:= 'C:\Program Files\PowerShell\7\pwsh.exe';
end;

function IntegrityOk(const pDb: string): Boolean; forward;
function FilesIn(const pDb: string): Integer; forward;

constructor TWide.Create(pRec: TC4Rec; const pWork, pPristine: string);
begin
  inherited Create;
  FRec:= pRec;
  FWork:= pWork;
  FPristine:= pPristine;
  FBig:= TPath.Combine(pWork, 'bigsrc');
end;

destructor TWide.Destroy;
begin
  for var E: TWideEng in FEngs do
    E.Free;
  inherited Destroy;
end;

function TWide.Start(const pExe: string; const pArgs: array of string; const pEnvName, pEnvVal: string): TWideEng;
begin
  Result:= TWideEng.Create;
  FEngs:= FEngs + [Result];
  if pEnvName <> '' then
    TS4.SetEnv(pEnvName, pEnvVal);
  try
    var Before: TArray<Cardinal>:= TS6.ChildPids(ExtractFileName(pExe));
    Result.Pipe:= TT4fPipe.Create(pExe, pArgs, FWork);
    Result.Pid:= TS6.NewChild(ExtractFileName(pExe), Before);
  finally
    if pEnvName <> '' then
      TS4.SetEnv(pEnvName, '');
  end;
end;

procedure TWide.Drain;
begin
  for var E: TWideEng in FEngs do
    if (E.Pipe <> nil) and not E.Pipe.Exited then
      E.Pipe.ReadToEnd(DRAIN_MS);
end;

function TWide.WaitUntil(const pPred: TFunc<Boolean>; pMs: Integer): Boolean;
begin
  var Deadline: UInt64:= GetTickCount64 + UInt64(pMs) * WAIT_SCALE;
  repeat
    Drain;
    if pPred() then
      Exit(True);
    Sleep(SLICE_MS);
  until GetTickCount64 > Deadline;
  Result:= pPred();
end;

function TWide.ErrHas(pE: TWideEng; const pRx: string; pMs: Integer): Boolean;
begin
  Result:= WaitUntil(function: Boolean
    begin
      Result:= TS6.Has(pE.Pipe.StdErr, pRx);
    end, pMs);
end;

function TWide.Exited(pE: TWideEng; pMs: Integer): Boolean;
begin
  Result:= WaitUntil(function: Boolean
    begin
      Result:= pE.Pipe.WaitExit(0);
    end, pMs);
end;

function TWide.LeafOf(pE: TWideEng; pMs: Integer): string;
begin
  var Rx: string:= 'control channel listening on \\\\\.\\pipe\\(\S+)';
  ErrHas(pE, Rx, pMs);
  var M: TMatch:= TRegEx.Match(pE.Pipe.StdErr, Rx);
  Result:= (if M.Success then M.Groups[1].Value else '');
  pE.Leaf:= Result;
end;

function TWide.Verb(const pArgs: array of string): TS6Verb;
begin
  Result:= TS6Verb.Create(TS2.Exe, pArgs, FWork);
  var Deadline: UInt64:= GetTickCount64 + VERB_MS;
  while (GetTickCount64 < Deadline) and not Result.Finish(SLICE_MS) do
    Drain;
end;

function TWide.Stager(const pTarget, pDb: string; out pExit: Integer): string;
begin
  var P: TT4fPipe:= TT4fPipe.Create(PwshPath, ['-NoProfile', '-File', TDLPaths.Repo('build\stage-engine.ps1'), '-FreshExe', TS2.Exe, '-Target', pTarget,
    '-TimeoutSec', '150', '-HoldSeconds', '1', '-StandDownWaitSec', '120', '-StandDownDb', pDb], FWork);
  try
    P.CloseStdIn;
    Result:= '';
    var Deadline: UInt64:= GetTickCount64 + STAGER_MS;
    while (GetTickCount64 < Deadline) and not P.WaitExit(0) do
    begin
      Result:= Result + P.ReadToEnd(SLICE_MS);
      Drain;
    end;
    Result:= Result + P.ReadToEnd(EXIT_MS) + P.StdErr;
    pExit:= P.ExitCode;
  finally
    P.Free;
  end;
end;

function IntegrityOk(const pDb: string): Boolean;
begin
  try
    Result:= TS8Sql.Scalar(pDb, 'PRAGMA integrity_check') = 'ok';
  except
    Result:= False;
  end;
end;

function FilesIn(const pDb: string): Integer;
begin
  try
    Result:= StrToIntDef(TS8Sql.Scalar(pDb, 'SELECT count(*) AS n FROM files'), -1);
  except
    Result:= -1;
  end;
end;

function TWide.MakeTarget(const pName: string): string;
begin
  var D: string:= TPath.Combine(FWork, 'stage-' + pName);
  TDirectory.CreateDirectory(D);
  for var F: string in TDirectory.GetFiles(ExtractFileDir(TS2.Exe), '*.dll') do
    TFile.Copy(F, TPath.Combine(D, ExtractFileName(F)), True);
  Result:= TPath.Combine(D, 'drag-lint.exe');
  TFile.Copy(TS2.Exe, Result, True);
end;

procedure TWide.WideSection;
begin
  TDirectory.CreateDirectory(FBig);
  for var I: Integer:= 1 to BIG_FILES do
    S8WriteAscii(TPath.Combine(FBig, Format('BigUnit%d.pas', [I])), Format('unit BigUnit%0:d;'#10#10'interface'#10#10'procedure Big%0:d;'#10#10'implementation'#10#10 +
      'procedure Big%0:d;'#10'begin'#10'end;'#10#10'end.'#10, [I]));
  var Db: string:= TT4fDb.Guard(TPath.Combine(FWork, 'w1.sqlite'));
  var W1: TWideEng:= Start(TS2.Exe, ['index', FBig, '--db', Db], 'DRAGLINT_TEST_INDEX_FILE_DELAY_MS', SLOW_INDEX_MS);
  var Leaf1: string:= LeafOf(W1, START_MS);
  FRec.Add(ID_W1A, Leaf1 <> '', Leaf1);
  ErrHas(W1, '\[\d+/\d+\]', WALK_MS);
  FRec.Add(ID_W1B, not W1.Pipe.WaitExit(0));
  var Wv: TS6Verb:= Verb(['shutdown', '--db', Db, '--wait', '30']);
  try
    var Pid: string:= IntToStr(W1.Pid);
    FRec.Add(ID_W1D1, TS6.Has(Wv.Out, '(?m)^\s*pid\s+' + Pid + '\s+index\s'), Wv.Out);
    FRec.Add(ID_W1C, (Wv.ExitCode = 0) and TS6.Has(Wv.Out, 'pid\s+' + Pid + '\b.*exiting'), Wv.Out + Wv.Err);
  finally
    Wv.Free;
  end;
  FRec.Add(ID_W1D2, Exited(W1, EXIT_MS) and (W1.Pipe.ExitCode = STAND_DOWN_CODE), 'code ' + IntToStr(W1.Pipe.ExitCode));
  FRec.Add(ID_W1E, SidecarsOf(Db) = '', 'sidecars=' + SidecarsOf(Db));
  FRec.Add(ID_W1F, IntegrityOk(Db));
  var Partial: Integer:= FilesIn(Db);
  FRec.Add(ID_W1G, (Partial > 0) and (Partial < BIG_FILES), Format('files=%d of %d', [Partial, BIG_FILES]));
  var Re: TS6Verb:= Verb(['index', FBig, '--db', Db]);
  try
    FRec.Add(ID_W1H, Re.ExitCode = 0, 'exit ' + IntToStr(Re.ExitCode));
  finally
    Re.Free;
  end;
  FRec.Add(ID_W1I, FilesIn(Db) = BIG_FILES, 'files=' + IntToStr(FilesIn(Db)));
  FRec.Add(ID_W1J, IntegrityOk(Db));
  // lint-all: stops between files and reports partial
  var W2: TWideEng:= Start(TS2.Exe, ['lint-all', '--db', Db], 'DRAGLINT_TEST_LINT_FILE_DELAY_MS', SLOW_LINT_MS);
  var Leaf2: string:= LeafOf(W2, LEAF_LINT_MS);
  FRec.Add(ID_W2A, Leaf2 <> '', Leaf2);
  ErrHas(W2, 'lint-all: \[\d+/\d+\]', WALK_MS);
  var Wv2: TS6Verb:= Verb(['shutdown', '--db', Db, '--wait', '30']);
  try
    FRec.Add(ID_W2B, (Wv2.ExitCode = 0) and TS6.Has(Wv2.Out, 'pid\s+' + IntToStr(W2.Pid) + '\b.*exiting'), Wv2.Out + Wv2.Err);
  finally
    Wv2.Free;
  end;
  FRec.Add(ID_W2C, Exited(W2, EXIT_MS) and (W2.Pipe.ExitCode = STAND_DOWN_CODE));
  FRec.Add(ID_W2D, ErrHas(W2, 'PARTIAL', NOTE_MS));
  var Side2: string:= SidecarsOf(Db);  // read before the integrity check: a read-only open of a WAL file may itself leave a -shm
  FRec.Add(ID_W2E, IntegrityOk(Db) and (Side2 = ''), 'sidecars=' + Side2);
  PositiveControl(Leaf1);
end;

procedure TWide.PositiveControl(const pLeafW1: string);
begin
  var Db: string:= TT4fDb.Guard(TPath.Combine(FWork, 'w3.sqlite'));
  var W3: TWideEng:= Start(TS2.Exe, ['index', FBig, '--db', Db], 'DRAGLINT_TEST_INDEX_FILE_DELAY_MS', FAST_INDEX_MS);
  FRec.Add(ID_WP1, Exited(W3, PLAIN_DONE_MS) and (W3.Pipe.ExitCode = 0) and (FilesIn(Db) = BIG_FILES), 'files=' + IntToStr(FilesIn(Db)));
  FRec.Add(ID_WP2, not PipeThere(pLeafW1));
end;

procedure TWide.StageSection;
begin
  var StDb: string:= TT4fDb.Guard(TPath.Combine(FWork, 'st1.sqlite'));
  var Tgt1: string:= MakeTarget('idx');
  var S1: TWideEng:= Start(Tgt1, ['index', FBig, '--db', StDb], 'DRAGLINT_TEST_INDEX_FILE_DELAY_MS', SLOW_INDEX_MS);
  LeafOf(S1, START_MS);
  ErrHas(S1, '\[\d+/\d+\]', WALK_MS);
  FRec.Add(ID_ST1A, not S1.Pipe.WaitExit(0));
  var Ex1: Integer;
  var Out1: string:= Stager(Tgt1, StDb, Ex1);
  FRec.Add(ID_ST1B, Ex1 = 0, Out1);
  FRec.Add(ID_ST1C, Exited(S1, EXIT_MS) and (S1.Pipe.ExitCode = STAND_DOWN_CODE));
  FRec.Add(ID_ST1D, Out1.Contains('nothing was killed') and not Out1.Contains('stopped PID'));
  FRec.Add(ID_ST1E, Md5Of(Tgt1) = Md5Of(TS2.Exe));
  var SideSt: string:= SidecarsOf(StDb);  // read before the integrity check, as W2e
  FRec.Add(ID_ST1F, IntegrityOk(StDb) and (SideSt = ''), 'sidecars=' + SideSt);
  var Tgt2: string:= MakeTarget('srv');
  var StDb2: string:= TT4fDb.Guard(TPath.Combine(FWork, 'st2.sqlite'));
  TFile.Copy(FPristine, StDb2, True);
  var S2: TWideEng:= Start(Tgt2, ['serve', '--db', StDb2], '', '');
  Sleep(SERVE_SETTLE_MS);
  FRec.Add(ID_ST2A, not S2.Pipe.WaitExit(0));
  var Ex2: Integer;
  var Out2: string:= Stager(Tgt2, StDb2, Ex2);
  FRec.Add(ID_ST2B, (Ex2 = 0) and Out2.Contains('stopped PID'), Out2);
  FRec.Add(ID_ST2C, Exited(S2, EXIT_MS) and (Md5Of(Tgt2) = Md5Of(TS2.Exe)));
  var Text: string:= TS6.Repo('installer\drag-lint.iss');
  FRec.Add(ID_ST3, Text.Contains('sh' + 'utdown --all --wait') and TS6.Has(Text, '(?s)function PrepareToInstall.*?StopRunningEngines;'));
end;

procedure TWide.Go;
begin
  WideSection;
  StageSection;
end;

class function TS6Wide.Ids: TArray<string>;
begin
  Result:= [ID_W1A, ID_W1B, ID_W1D1, ID_W1C, ID_W1D2, ID_W1E, ID_W1F, ID_W1G, ID_W1H, ID_W1I, ID_W1J, ID_W2A, ID_W2B, ID_W2C, ID_W2D, ID_W2E, ID_WP1, ID_WP2,
    ID_ST1A, ID_ST1B, ID_ST1C, ID_ST1D, ID_ST1E, ID_ST1F, ID_ST2A, ID_ST2B, ID_ST2C, ID_ST3];
end;

class procedure TS6Wide.Run(pRec: TC4Rec; const pWork, pPristine: string);
begin
  var W: TWide:= TWide.Create(pRec, pWork, pPristine);
  try
    W.Go;
  finally
    W.Free;
  end;
end;

end.
