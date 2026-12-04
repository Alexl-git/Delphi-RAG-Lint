unit DLT.T2n1.HoldOwners;

/// <summary>Twin of run_v159_HOLD_owners.ps1, part A: per-owner engine holds (`ide-release --owner X`, v159 HOLD): two holders do not release each other's hold, a 1.58 bare hold file is honoured and survives an owned resume, the bare file carries the longest live deadline, a bare --resume clears only the unowned hold, --resume --all clears all, a bad --owner is refused, and a reader holding the bare file open never leaves a stale or adopted hold (A7, A8, A8b).</summary>
/// <remarks>PARTIAL: part B (build\stage-engine.ps1 resumes only the hold it wrote, driven through pwsh jobs and hard-linked engine copies, B0..B4) has no twin. Nothing real is held: LOCALAPPDATA is redirected to a scratch folder for this fixture (restored after) and the engine runs as a child process (DLTESTER_ENGINE_EXE), which inherits it. Category t2n1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v159_HOLD_owners.ps1 part A twin.</summary>
  [TestFixture]
  [Category('t2n1')]
  TDLT2n1HoldOwnersTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure O3HoldOwnersCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.JSON,
  System.DateUtils,
  System.Threading,
  Winapi.Windows,
  DLT.Paths,
  DLT.Process;

type
  /// <summary>The hold folder of one run and the engine to drive.</summary>
  THoldEnv = class
  strict private
    FExe: string;
    FWork: string;
    FHoldDir: string;
    FMirror: string;
  public
    /// <summary>Sets up the paths.</summary>
    /// <param name="pExe">Engine exe.</param>
    /// <param name="pWork">Scratch folder.</param>
    constructor Create(const pExe, pWork: string);
    /// <summary>Runs the engine with arguments.</summary>
    /// <param name="pArgs">Arguments.</param>
    /// <returns>The process result.</returns>
    function Run(const pArgs: array of string): TDLProcResult;
    /// <summary>Parsed `ide-release --status --json`; nil when it failed. The caller frees it.</summary>
    /// <returns>The JSON object or nil.</returns>
    function Status: TJSONValue;
    /// <summary>The bare engine-hold file.</summary>
    property Mirror: string read FMirror;
    /// <summary>Removes every hold and recreates the folder.</summary>
    procedure ClearHolds;
    /// <summary>What a 1.58 engine writes: one ASCII deadline in the bare file.</summary>
    /// <param name="pSecs">Seconds from now.</param>
    procedure WriteLegacyHold(pSecs: Integer);
    /// <summary>The deadline in the bare file: 0 when absent, -1 when unreadable.</summary>
    /// <returns>The epoch seconds.</returns>
    function MirrorDeadline: Int64;
    /// <summary>Seconds since the epoch now.</summary>
    /// <returns>The epoch seconds.</returns>
    function NowEpoch: Int64;
  end;

constructor THoldEnv.Create(const pExe, pWork: string);
begin
  inherited Create;
  FExe:= pExe;
  FWork:= pWork;
  FHoldDir:= TPath.Combine(pWork, 'appdata\drag-lint');
  FMirror:= TPath.Combine(FHoldDir, 'engine-hold');
  TDirectory.CreateDirectory(FHoldDir);
end;

function THoldEnv.Run(const pArgs: array of string): TDLProcResult;
begin
  Result:= TDLProcess.Run(FExe, pArgs, FWork);
end;

function THoldEnv.Status: TJSONValue;
begin
  Result:= nil;
  var R: TDLProcResult:= Run(['ide-release', '--status', '--json']);
  if R.ExitCode <> 0 then
    Exit;
  var B: Integer:= R.StdOut.IndexOf('{');
  if B >= 0 then
    Result:= TJSONObject.ParseJSONValue(R.StdOut.Substring(B));
end;

procedure THoldEnv.ClearHolds;
begin
  if TDirectory.Exists(FHoldDir) then
    TDirectory.Delete(FHoldDir, True);
  TDirectory.CreateDirectory(FHoldDir);
end;

function THoldEnv.NowEpoch: Int64;
begin
  Result:= DateTimeToUnix(Now, False);
end;

procedure THoldEnv.WriteLegacyHold(pSecs: Integer);
begin
  TFile.WriteAllText(FMirror, IntToStr(NowEpoch + pSecs), TEncoding.ASCII);
end;

function THoldEnv.MirrorDeadline: Int64;
begin
  Result:= 0;
  if not TFile.Exists(FMirror) then
    Exit;
  if not TryStrToInt64(TFile.ReadAllText(FMirror).Trim, Result) then
    Result:= -1;
end;

/// <summary>The owners of the holds of a status answer.</summary>
function OwnersOf(pJ: TJSONValue): TArray<string>;
begin
  Result:= nil;
  for var O: TJSONObject in C4Objs(pJ, 'holds') do
    Result:= Result + [C4Str(O, 'owner')];
end;

/// <summary>True when the list holds the name.</summary>
function Has(const pList: TArray<string>; const pName: string): Boolean;
begin
  Result:= False;
  for var S: string in pList do
    if SameText(S, pName) then
      Exit(True);
end;

/// <summary>The detail text of a status answer.</summary>
function Det(pJ: TJSONValue): string;
begin
  Result:= (if pJ = nil then '<no status>' else 'held=' + C4Str(pJ, 'held') + ' owners=' + string.Join(',', OwnersOf(pJ)) + ' left=' + C4Str(pJ, 'seconds_left'));
end;

/// <summary>Starts an engine run on a thread, holds the bare file open (read, deny write) for a time, and returns the run's result.</summary>
function RunWhileReaderHolds(pEnv: THoldEnv; const pArgs: array of string; pHoldMs: Integer): TDLProcResult;
begin
  var Args: TArray<string>:= nil;
  for var A: string in pArgs do
    Args:= Args + [A];
  var Res: TDLProcResult;
  var Stream: TFileStream:= TFileStream.Create(pEnv.Mirror, fmOpenRead or fmShareDenyWrite);
  var T: ITask:= TTask.Run(
    procedure
    begin
      Res:= pEnv.Run(Args);
    end);
  try
    Sleep(pHoldMs);
  finally
    Stream.Free;
  end;
  T.Wait;
  Result:= Res;
end;

procedure TDLT2n1HoldOwnersTest.SetupFixture;  // dl:ok cyclomatic-complexity@a9ab -- REVIEWED 2026-12-04 DTEST2n: one-script twin: straight-line list of the runner checks
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2nhold');
  var SavedLocal: string:= GetEnvironmentVariable('LOCALAPPDATA');
  var Exe: string:= TDLPaths.EngineExe;
  FRec.Add('engine exe found', Exe <> '', 'DLTESTER_ENGINE_EXE is not set and no tree engine exists');
  if Exe = '' then
  begin
    Fx.Free;
    Exit;
  end;
  var Env: THoldEnv:= THoldEnv.Create(Exe, Fx.Work);
  SetEnvironmentVariable('LOCALAPPDATA', PChar(Fx.P('appdata')));
  try
    // A1 two owners do not release each other
    Env.ClearHolds;
    var R1: TDLProcResult:= Env.Run(['ide-release', '--seconds', '300', '--owner', 'build-1']);
    var R2: TDLProcResult:= Env.Run(['ide-release', '--seconds', '300', '--owner', 'reparse-1']);
    FRec.Add('A1 two owned holds are written', (R1.ExitCode = 0) and (R2.ExitCode = 0) and TFile.Exists(Env.Mirror), IntToStr(R1.ExitCode) + '/' + IntToStr(R2.ExitCode) + ' ' + R1.Both);
    Env.Run(['ide-release', '--resume', '--owner', 'build-1']);
    var S: TJSONValue:= Env.Status;
    try
      FRec.Add('A1 build-1''s resume leaves reparse-1''s hold', (S <> nil) and C4IsTrue(S, 'held') and Has(OwnersOf(S), 'reparse-1') and not Has(OwnersOf(S), 'build-1'), Det(S));
    finally
      S.Free;
    end;
    Env.Run(['ide-release', '--resume', '--owner', 'reparse-1']);
    S:= Env.Status;
    try
      FRec.Add('A1 the last owner resumes: not held, no bare file left', (S <> nil) and not C4IsTrue(S, 'held') and not TFile.Exists(Env.Mirror), Det(S));
    finally
      S.Free;
    end;

    // A2 a 1.58 hold survives an owned hold + resume
    Env.ClearHolds;
    Env.WriteLegacyHold(300);  // dl:ok magic-literal@8ee5, large-magic-number@8ee5 -- REVIEWED 2026-12-04 DTEST2n: expected value copied from the runner check
    Env.Run(['ide-release', '--seconds', '60', '--owner', 'build-2']);
    Env.Run(['ide-release', '--resume', '--owner', 'build-2']);
    S:= Env.Status;
    try
      FRec.Add('A2 a 1.58 hold survives an owned hold and its resume', (S <> nil) and C4IsTrue(S, 'held') and (C4Int(S, 'seconds_left') >= 250), Det(S));  // dl:ok large-magic-number@cf52, magic-literal@cf52 -- REVIEWED 2026-12-04 DTEST2n: expected value copied from the runner check
      FRec.Add('A2 status names it the unowned hold', Has(OwnersOf(S), 'unowned'), Det(S));
    finally
      S.Free;
    end;

    // A3 the bare file carries the LONGEST live deadline
    Env.ClearHolds;
    Env.WriteLegacyHold(100);  // dl:ok magic-literal@0948 -- REVIEWED 2026-12-04 DTEST2n: expected value copied from the runner check
    Env.Run(['ide-release', '--seconds', '600', '--owner', 'build-3']);
    var D: Int64:= Env.MirrorDeadline;
    FRec.Add('A3 the bare file is one deadline, the longest live one', D >= Env.NowEpoch + 590, 'deadline-now=' + IntToStr(D - Env.NowEpoch));  // dl:ok large-magic-number@38b6, magic-literal@38b6 -- REVIEWED 2026-12-04 DTEST2n: expected value copied from the runner check
    Env.Run(['ide-release', '--resume', '--owner', 'build-3']);
    S:= Env.Status;
    try
      FRec.Add('A3 after the owner resumes, the shorter 1.58 hold is still there', (S <> nil) and C4IsTrue(S, 'held') and (C4Int(S, 'seconds_left') <= 100) and (C4Int(S, 'seconds_left') >= 50), Det(S));  // dl:ok magic-literal@49e6 -- REVIEWED 2026-12-04 DTEST2n: expected value copied from the runner check
    finally
      S.Free;
    end;

    // A4 a bare --resume clears only the unowned hold
    Env.ClearHolds;
    Env.WriteLegacyHold(300);  // dl:ok large-magic-number@8ee5, magic-literal@8ee5 -- REVIEWED 2026-12-04 DTEST2n: expected value copied from the runner check
    Env.Run(['ide-release', '--seconds', '200', '--owner', 'build-4']);
    Env.Run(['ide-release', '--resume']);
    S:= Env.Status;
    try
      FRec.Add('A4 a bare --resume leaves an owned hold', (S <> nil) and C4IsTrue(S, 'held') and Has(OwnersOf(S), 'build-4') and not Has(OwnersOf(S), 'unowned'), Det(S));
    finally
      S.Free;
    end;
    var Md: Int64:= Env.MirrorDeadline - Env.NowEpoch;
    FRec.Add('A4 and the bare file now carries the owned deadline', (Md > 0) and (Md <= 200), 'deadline-now=' + IntToStr(Md));  // dl:ok large-magic-number@0a97, magic-literal@0a97 -- REVIEWED 2026-12-04 DTEST2n: expected value copied from the runner check

    // A5 --resume --all clears every hold
    Env.Run(['ide-release', '--seconds', '200', '--owner', 'other-5']);
    var R: TDLProcResult:= Env.Run(['ide-release', '--resume', '--all']);
    S:= Env.Status;
    try
      FRec.Add('A5 --resume --all clears every hold', (R.ExitCode = 0) and (S <> nil) and not C4IsTrue(S, 'held') and (Length(OwnersOf(S)) = 0) and not TFile.Exists(Env.Mirror), 'rc=' + IntToStr(R.ExitCode) + ' ' + Det(S));
    finally
      S.Free;
    end;

    // A6 an owner name that is not a plain token is refused, and writes nothing
    Env.ClearHolds;
    R:= Env.Run(['ide-release', '--seconds', '60', '--owner', '..\evil']);
    FRec.Add('A6 an invalid --owner is refused', (R.ExitCode <> 0) and not TFile.Exists(Env.Mirror), 'rc=' + IntToStr(R.ExitCode));
    R:= Env.Run(['ide-release', '--seconds', '60', '--owner', 'ok_name.7']);
    FRec.Add('A6 positive control: a valid --owner is accepted', (R.ExitCode = 0) and TFile.Exists(Env.Mirror), 'rc=' + IntToStr(R.ExitCode));

    // A7 a reader with the bare file open must not leave a stale hold
    Env.ClearHolds;
    Env.Run(['ide-release', '--seconds', '300', '--owner', 'hold-7']);
    R:= RunWhileReaderHolds(Env, ['ide-release', '--resume', '--owner', 'hold-7'], 600);  // dl:ok large-magic-number@b046, magic-literal@b046 -- REVIEWED 2026-12-04 DTEST2n: expected value copied from the runner check
    S:= Env.Status;
    try
      FRec.Add('A7 a resume while a reader holds the bare file briefly retries and lands', (R.ExitCode = 0) and (S <> nil) and not C4IsTrue(S, 'held') and (Length(OwnersOf(S)) = 0), 'rc=' + IntToStr(R.ExitCode) + ' ' + Det(S));
    finally
      S.Free;
    end;
    Env.ClearHolds;
    Env.Run(['ide-release', '--seconds', '300', '--owner', 'hold-7']);
    R:= RunWhileReaderHolds(Env, ['ide-release', '--resume', '--owner', 'hold-7'], 4000);  // dl:ok large-magic-number@a7e6, magic-literal@a7e6 -- REVIEWED 2026-12-04 DTEST2n: expected value copied from the runner check
    FRec.Add('A7 a resume blocked past its retries reports failure', R.ExitCode <> 0, 'rc=' + IntToStr(R.ExitCode));
    S:= Env.Status;
    try
      FRec.Add('A7 after the failed resume the owner still holds (nothing half-applied)', (S <> nil) and Has(OwnersOf(S), 'hold-7') and not Has(OwnersOf(S), 'unowned'), Det(S));
    finally
      S.Free;
    end;
    R:= Env.Run(['ide-release', '--resume', '--owner', 'hold-7']);  // dl:ok duplicate-code@a5b3 -- REVIEWED 2026-12-04 DTEST2n: the A8 and A8b stanzas repeat the runner steps (lock the bare file, run, read the status)
    S:= Env.Status;
    try
      FRec.Add('A7 the retried resume clears the hold (no unowned adoption)', (R.ExitCode = 0) and (S <> nil) and not C4IsTrue(S, 'held') and (Length(OwnersOf(S)) = 0) and not TFile.Exists(Env.Mirror), 'rc=' + IntToStr(R.ExitCode) + ' ' + Det(S));
    finally
      S.Free;
    end;

    // A8 an owner SHORTENING its own longest hold while a reader blocks the bare file past the retries
    Env.ClearHolds;
    Env.Run(['ide-release', '--seconds', '300', '--owner', 'hold-8']);
    R:= RunWhileReaderHolds(Env, ['ide-release', '--seconds', '60', '--owner', 'hold-8'], 4000);  // dl:ok magic-literal@34ed, large-magic-number@34ed -- REVIEWED 2026-12-04 DTEST2n: expected value copied from the runner check
    FRec.Add('A8 a shortening hold blocked past its retries reports failure', R.ExitCode <> 0, 'rc=' + IntToStr(R.ExitCode));
    S:= Env.Status;
    try
      FRec.Add('A8 after the failed shortening the owner holds its OLD deadline, nothing unowned', (S <> nil) and Has(OwnersOf(S), 'hold-8') and not Has(OwnersOf(S), 'unowned') and (C4Int(S, 'seconds_left') >= 250), Det(S));  // dl:ok magic-literal@6dc0, large-magic-number@6dc0 -- REVIEWED 2026-12-04 DTEST2n: expected value copied from the runner check
    finally
      S.Free;
    end;
    R:= Env.Run(['ide-release', '--seconds', '60', '--owner', 'hold-8']);
    S:= Env.Status;
    try
      FRec.Add('A8 the retried shortening lands: one owner, the short deadline, in the bare file too', (R.ExitCode = 0) and (S <> nil) and (Length(OwnersOf(S)) = 1) and (C4Int(S, 'seconds_left') <= 60) and (Env.MirrorDeadline - Env.NowEpoch <= 60), 'rc=' + IntToStr(R.ExitCode) + ' ' + Det(S));  // dl:ok magic-literal@0250 -- REVIEWED 2026-12-04 DTEST2n: expected value copied from the runner check
    finally
      S.Free;
    end;
    // A8b a LENGTHENING hold blocked the same way also fails, and leaves no unowned hold either
    Env.Run(['ide-release', '--resume', '--all']);
    Env.Run(['ide-release', '--seconds', '60', '--owner', 'hold-8']);
    R:= RunWhileReaderHolds(Env, ['ide-release', '--seconds', '300', '--owner', 'hold-8'], 4000);  // dl:ok magic-literal@b129, large-magic-number@b129 -- REVIEWED 2026-12-04 DTEST2n: expected value copied from the runner check
    S:= Env.Status;
    try
      FRec.Add('A8b a blocked lengthening fails and adopts nothing', (R.ExitCode <> 0) and (S <> nil) and Has(OwnersOf(S), 'hold-8') and not Has(OwnersOf(S), 'unowned'), 'rc=' + IntToStr(R.ExitCode) + ' ' + Det(S));
    finally
      S.Free;
    end;
  finally
    SetEnvironmentVariable('LOCALAPPDATA', PChar(SavedLocal));
    Env.Free;
    Fx.Free;
  end;
end;

procedure TDLT2n1HoldOwnersTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2n1HoldOwnersTest.O3HoldOwnersCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('O3HoldOwnersCheck', ['engine exe found', 'A1 two owned holds are written', 'A1 build-1''s resume leaves reparse-1''s hold', 'A1 the last owner resumes: not held, no bare file left',
    'A2 a 1.58 hold survives an owned hold and its resume', 'A2 status names it the unowned hold', 'A3 the bare file is one deadline, the longest live one',
    'A3 after the owner resumes, the shorter 1.58 hold is still there', 'A4 a bare --resume leaves an owned hold', 'A4 and the bare file now carries the owned deadline',
    'A5 --resume --all clears every hold', 'A6 an invalid --owner is refused', 'A6 positive control: a valid --owner is accepted',
    'A7 a resume while a reader holds the bare file briefly retries and lands', 'A7 a resume blocked past its retries reports failure',
    'A7 after the failed resume the owner still holds (nothing half-applied)', 'A7 the retried resume clears the hold (no unowned adoption)',
    'A8 a shortening hold blocked past its retries reports failure', 'A8 after the failed shortening the owner holds its OLD deadline, nothing unowned',
    'A8 the retried shortening lands: one owner, the short deadline, in the bare file too', 'A8b a blocked lengthening fails and adopts nothing']);
  TDUnitX.RegisterTestFixture(TDLT2n1HoldOwnersTest);

end.
