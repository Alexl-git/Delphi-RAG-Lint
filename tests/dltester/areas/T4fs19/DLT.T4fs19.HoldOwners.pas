unit DLT.T4fs19.HoldOwners;

/// <summary>Twin of run_v159_HOLD_owners.ps1 (v159 HOLD; REV-158 nits 2, 3, 4): per-owner engine holds. Part A (`ide-release --owner X`): two holders do not release each other's hold, a hold written by a 1.58 engine (the bare engine-hold file) is honoured and survives an owned resume, the bare file carries the LONGEST live deadline, a bare --resume clears only the unowned hold, --resume --all clears every hold, an invalid --owner is refused, and a reader holding the bare file open never leaves a stale or adopted hold (A7, A8, A8b). Part B (behaviour): build\stage-engine.ps1 resumes ONLY the hold it wrote, driven for real on a locked target; the same stager with its resume call deleted must leave the hold behind (positive control).</summary>
/// <remarks>Twin of run_v159_HOLD_owners.ps1, parts A and B (A1..A8b, B0..B4 = 30 checks, 1:1). Nothing real is held: LOCALAPPDATA is redirected to a scratch folder for the whole fixture (restored in the finally) and every child inherits it. Part A drives the engine (DLTESTER_ENGINE_EXE) with the bare file held open on a thread, as the runner does with Start-Process. Part B spawns the PowerShell stager (build\stage-engine.ps1, the SUBJECT, outside tests\) against a drag-lint.exe target this twin locks exclusively (no drag-lint process holds it, so nothing is stood down or killed); the engine copies are hard links (the DLLs and the exe) as in the runner; the live stdout of the stager is read until it has written its hold, then the target is released. The mutant is the stager text with its `Resume-EngineHold` call lines deleted. Category T4fs19.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v159_HOLD_owners.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs19')]
  TDLT4fs19HoldOwnersTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One case per Check of the runner (A1..A8b, B0..B4).</summary>
    /// <param name="pId">The runner's Check name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S19HoldOwnersCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.JSON,
  System.DateUtils,
  System.Threading,
  System.StrUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common;

type
  /// <summary>The parts of `ide-release --status --json` the runner reads.</summary>
  THoldState = record
    Ok: Boolean;
    Held: Boolean;
    Left: Integer;
    Owners: TArray<string>;
    /// <summary>The runner's "held=.. owners=.. left=.." detail.</summary>
    /// <returns>The text.</returns>
    function Det: string;
    /// <summary>True when an owner of that name holds.</summary>
    /// <param name="pName">The owner.</param>
    /// <returns>Whether it is among the owners.</returns>
    function Has(const pName: string): Boolean;
  end;

  /// <summary>One result of a stager run on a locked target.</summary>
  TStageResult = record
    Out: string;
    Staged: Boolean;
    Recovered: Boolean;
  end;

  /// <summary>The hold folder of one run, the engine to drive and the stager helpers.</summary>
  THoldEnv = class  // dl:ok high-response@a5f4 -- REVIEWED 2026-12-09 DTEST4F: one class models the runner helper set (engine run, status, hold files, stager); splitting it would scatter one scratch environment
  strict private
    FExe: string;
    FWork: string;
    FHoldDir: string;
    FMirror: string;
    FPwsh: string;
    FRunNo: Integer;
    procedure Link(const pTarget, pNew: string);
  public
    /// <summary>Sets up the paths.</summary>
    /// <param name="pExe">The engine exe.</param>
    /// <param name="pWork">The scratch folder (appdata lives below it).</param>
    constructor Create(const pExe, pWork: string);
    /// <summary>Runs the engine with arguments.</summary>
    /// <param name="pArgs">Arguments.</param>
    /// <returns>The process result.</returns>
    function Run(const pArgs: array of string): TDLProcResult;
    /// <summary>The runner's Status: `ide-release --status --json` parsed.</summary>
    /// <returns>The state; Ok is false when the call failed or gave no JSON.</returns>
    function Status: THoldState;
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
    /// <summary>Runs the engine on a thread while this thread holds the bare file open (read, deny write) for a time.</summary>
    /// <param name="pArgs">The engine arguments.</param>
    /// <param name="pHoldMs">How long the reader holds the file.</param>
    /// <returns>The run's result.</returns>
    function RunWhileReaderHolds(const pArgs: array of string; pHoldMs: Integer): TDLProcResult;
    /// <summary>The runner's New-EngineDir: the four DLLs (and the exe) of the engine under test as hard links.</summary>
    /// <param name="pDir">The folder.</param>
    /// <param name="pWithExe">True to link drag-lint.exe too.</param>
    procedure NewEngineDir(const pDir: string; pWithExe: Boolean);
    /// <summary>The runner's Invoke-RecoveryStage: runs a stager script against a locked drag-lint.exe target until it has written its hold, then releases the target.</summary>
    /// <param name="pScript">The stage-engine.ps1 (or its mutant).</param>
    /// <param name="pFresh">The fresh engine exe the stager stages.</param>
    /// <returns>Its output, whether the target was staged and whether the recovery path ran.</returns>
    function RecoveryStage(const pScript, pFresh: string): TStageResult;
    /// <summary>The bare engine-hold file.</summary>
    property Mirror: string read FMirror;
    /// <summary>The scratch folder.</summary>
    property Work: string read FWork;
  end;

function THoldState.Det: string;
begin
  Result:= (if not Ok then '<no status>' else 'held=' + BoolToStr(Held, True) + ' owners=' + string.Join(',', Owners) + ' left=' + IntToStr(Left));
end;

function THoldState.Has(const pName: string): Boolean;
begin
  Result:= MatchText(pName, Owners);
end;

constructor THoldEnv.Create(const pExe, pWork: string);
begin
  inherited Create;
  FExe:= pExe;
  FWork:= pWork;
  FHoldDir:= TPath.Combine(pWork, 'appdata\drag-lint');
  FMirror:= TPath.Combine(FHoldDir, 'engine-hold');
  FPwsh:= FileSearch('pwsh.exe', GetEnvironmentVariable('PATH'));
  TDirectory.CreateDirectory(FHoldDir);
end;

function THoldEnv.Run(const pArgs: array of string): TDLProcResult;
begin
  Result:= TDLProcess.Run(FExe, pArgs, FWork);
end;

function THoldEnv.Status: THoldState;
begin
  Result:= Default(THoldState);
  var R: TDLProcResult:= Run(['ide-release', '--status', '--json']);
  if R.ExitCode <> 0 then
    Exit;
  var Text: string:= R.Both;
  var B: Integer:= Text.IndexOf('{');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Text.Substring(B));
  try
    if J is not TJSONObject then
      Exit;
    Result.Ok:= True;
    Result.Held:= C4IsTrue(J, 'held');
    Result.Left:= C4Int(J, 'seconds_left');
    for var H: TJSONObject in C4Objs(J, 'holds') do
      Result.Owners:= Result.Owners + [C4Str(H, 'owner')];
  finally
    J.Free;
  end;
end;

procedure THoldEnv.ClearHolds;
begin
  if TDirectory.Exists(FHoldDir) then
    TDirectory.Delete(FHoldDir, True);
  TDirectory.CreateDirectory(FHoldDir);
end;

function THoldEnv.NowEpoch: Int64;  // dl:ok method-could-be-static@63b4 -- REVIEWED 2026-12-09 DTEST4F: test helper kept on THoldEnv beside the runner helpers it mirrors
begin
  Result:= DateTimeToUnix(Now, False);
end;

procedure THoldEnv.WriteLegacyHold(pSecs: Integer);
begin
  TFile.WriteAllText(FMirror, IntToStr(NowEpoch + pSecs), TEncoding.ASCII);
end;

function THoldEnv.MirrorDeadline: Int64;
begin
  if not TFile.Exists(FMirror) then
    Exit(0);
  Result:= StrToInt64Def(TFile.ReadAllText(FMirror).Trim, -1);
end;

function THoldEnv.RunWhileReaderHolds(const pArgs: array of string; pHoldMs: Integer): TDLProcResult;
begin
  var Args: TArray<string>:= nil;
  for var A: string in pArgs do
    Args:= Args + [A];
  var Res: TDLProcResult;
  var Stream: TFileStream:= TFileStream.Create(FMirror, fmOpenRead or fmShareDenyWrite);
  var T: ITask:= TTask.Run(
    procedure
    begin
      Res:= Run(Args);
    end);
  try
    Sleep(pHoldMs);
  finally
    Stream.Free;
  end;
  T.Wait;
  Result:= Res;
end;

procedure THoldEnv.Link(const pTarget, pNew: string);  // dl:ok method-could-be-static@fb0f -- REVIEWED 2026-12-09 DTEST4F: test helper kept on THoldEnv beside the runner helpers it mirrors
begin
  if not CreateHardLink(PChar(pNew), PChar(pTarget), nil) then
    RaiseLastOSError;
end;

procedure THoldEnv.NewEngineDir(const pDir: string; pWithExe: Boolean);  // dl:ok boolean-flag-parameter@fadf -- REVIEWED 2026-12-09 DTEST4F: mirrors the runner New-EngineDir -WithExe switch
begin
  TDirectory.CreateDirectory(pDir);
  var ExeDir: string:= TPath.GetDirectoryName(FExe);
  for var N: string in ['sqlite3.dll', 'tree-sitter.dll', 'tree-sitter-delphi13.dll', 'tree-sitter-dfm.dll'] do
    if TFile.Exists(TPath.Combine(ExeDir, N)) then
      Link(TPath.Combine(ExeDir, N), TPath.Combine(pDir, N));
  if pWithExe then
    Link(FExe, TPath.Combine(pDir, 'drag-lint.exe'));
end;

function THoldEnv.RecoveryStage(const pScript, pFresh: string): TStageResult;
begin
  Inc(FRunNo);
  var Deploy: string:= TPath.Combine(FWork, 'deploy-' + IntToStr(FRunNo));
  NewEngineDir(Deploy, False);
  var Target: string:= TPath.Combine(Deploy, 'drag-lint.exe');
  TFile.WriteAllText(Target, 'OLD', TEncoding.ASCII);
  // Lock it the way a running image does; this twin is not a drag-lint process, so nothing is killed.
  var Stream: TFileStream:= TFileStream.Create(Target, fmOpenReadWrite or fmShareExclusive);
  var Pipe: TT4fPipe:= TT4fPipe.Create(FPwsh, ['-NoProfile', '-File', pScript, '-FreshExe', pFresh, '-Target', Target, '-TimeoutSec', '20', '-HoldSeconds', '300'], '');
  try
    Pipe.CloseStdIn;
    var Early: string:= '';
    var Deadline: UInt64:= GetTickCount64 + 40000;  // dl:ok large-magic-number@8e8d, magic-literal@8e8d -- REVIEWED 2026-12-09 DTEST4F: expected value or timeout copied from the runner check
    // Release once the stager has written its hold (its next line), so the recovery path is certain.
    while (GetTickCount64 < Deadline) and not Pipe.WaitExit(0) do
    begin
      var L: string;
      if Pipe.ReadLine(200, L) then  // dl:ok large-magic-number@920e, magic-literal@920e -- REVIEWED 2026-12-09 DTEST4F: expected value or timeout copied from the runner check
        Early:= Early + L + #10;
      if TRegEx.IsMatch(Early, 'hold off for|could not write the engine hold', [roIgnoreCase]) then
        Break;
    end;
    FreeAndNil(Stream);
    var Rest: string:= Pipe.ReadToEnd(60000);  // dl:ok large-magic-number@864c, magic-literal@864c -- REVIEWED 2026-12-09 DTEST4F: expected value or timeout copied from the runner check
    Pipe.WaitExit(60000);  // dl:ok large-magic-number@c891, magic-literal@c891 -- REVIEWED 2026-12-09 DTEST4F: expected value or timeout copied from the runner check
    Result.Out:= Early + Rest + Pipe.StdErr;
  finally
    Stream.Free;
    Pipe.Free;
  end;
  Result.Staged:= TFile.GetSize(Target) > 1000;  // dl:ok magic-literal@0030 -- REVIEWED 2026-12-09 DTEST4F: expected value or timeout copied from the runner check
  Result.Recovered:= TRegEx.IsMatch(Result.Out, 'staged after recovery', [roIgnoreCase]);
end;

procedure TDLT4fs19HoldOwnersTest.SetupFixture;  // dl:ok cyclomatic-complexity@9f17 -- REVIEWED 2026-12-09 DTEST4F: one-script twin: straight-line list of the runner checks
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs19-hold');
  var SavedLocal: string:= GetEnvironmentVariable('LOCALAPPDATA');
  var Env: THoldEnv:= THoldEnv.Create(TT3.Exe, Fx.Work);
  SetEnvironmentVariable('LOCALAPPDATA', PChar(Fx.P('appdata')));
  try
    // A1 two owners do not release each other
    Env.ClearHolds;
    var R1: TDLProcResult:= Env.Run(['ide-release', '--seconds', '300', '--owner', 'build-1']);
    var R2: TDLProcResult:= Env.Run(['ide-release', '--seconds', '300', '--owner', 'reparse-1']);
    FRec.Add('A1 two owned holds are written', (R1.ExitCode = 0) and (R2.ExitCode = 0), IntToStr(R1.ExitCode) + '/' + IntToStr(R2.ExitCode) + ' ' + R1.Both);
    Env.Run(['ide-release', '--resume', '--owner', 'build-1']);
    var S: THoldState:= Env.Status;
    FRec.Add('A1 build-1''s resume leaves reparse-1''s hold', S.Ok and S.Held and S.Has('reparse-1') and not S.Has('build-1'), S.Det);
    Env.Run(['ide-release', '--resume', '--owner', 'reparse-1']);
    S:= Env.Status;
    FRec.Add('A1 the last owner resumes: not held, no bare file left', S.Ok and not S.Held and not TFile.Exists(Env.Mirror), S.Det);

    // A2 a 1.58 hold survives an owned hold + resume
    Env.ClearHolds;
    Env.WriteLegacyHold(300);  // dl:ok large-magic-number@8ee5, magic-literal@8ee5 -- REVIEWED 2026-12-09 DTEST4F: expected value or timeout copied from the runner check
    Env.Run(['ide-release', '--seconds', '60', '--owner', 'build-2']);
    Env.Run(['ide-release', '--resume', '--owner', 'build-2']);
    S:= Env.Status;
    FRec.Add('A2 a 1.58 hold survives an owned hold and its resume', S.Ok and S.Held and (S.Left >= 250), S.Det);  // dl:ok large-magic-number@d130, magic-literal@d130 -- REVIEWED 2026-12-09 DTEST4F: expected value or timeout copied from the runner check
    FRec.Add('A2 status names it the unowned hold', S.Has('unowned'), string.Join(',', S.Owners));

    // A3 the bare file carries the LONGEST live deadline (what a 1.58 reader sees)
    Env.ClearHolds;
    Env.WriteLegacyHold(100);  // dl:ok magic-literal@0948 -- REVIEWED 2026-12-09 DTEST4F: expected value or timeout copied from the runner check
    Env.Run(['ide-release', '--seconds', '600', '--owner', 'build-3']);
    var D: Int64:= Env.MirrorDeadline;
    FRec.Add('A3 the bare file is one deadline, the longest live one', D >= Env.NowEpoch + 590, 'deadline-now=' + IntToStr(D - Env.NowEpoch));  // dl:ok large-magic-number@38b6, magic-literal@38b6 -- REVIEWED 2026-12-09 DTEST4F: expected value or timeout copied from the runner check
    Env.Run(['ide-release', '--resume', '--owner', 'build-3']);
    S:= Env.Status;
    FRec.Add('A3 after the owner resumes, the shorter 1.58 hold is still there', S.Ok and S.Held and (S.Left <= 100) and (S.Left >= 50), S.Det);  // dl:ok magic-literal@ec63 -- REVIEWED 2026-12-09 DTEST4F: expected value or timeout copied from the runner check

    // A4 a bare --resume clears only the unowned hold
    Env.ClearHolds;
    Env.WriteLegacyHold(300);  // dl:ok large-magic-number@8ee5, magic-literal@8ee5 -- REVIEWED 2026-12-09 DTEST4F: expected value or timeout copied from the runner check
    Env.Run(['ide-release', '--seconds', '200', '--owner', 'build-4']);
    Env.Run(['ide-release', '--resume']);
    S:= Env.Status;
    FRec.Add('A4 a bare --resume leaves an owned hold', S.Ok and S.Held and S.Has('build-4') and not S.Has('unowned'), S.Det);
    var Md: Int64:= Env.MirrorDeadline - Env.NowEpoch;
    FRec.Add('A4 and the bare file now carries the owned deadline', (Md > 0) and (Md <= 200), 'deadline-now=' + IntToStr(Md));  // dl:ok large-magic-number@0a97, magic-literal@0a97 -- REVIEWED 2026-12-09 DTEST4F: expected value or timeout copied from the runner check

    // A5 --resume --all clears every hold
    Env.Run(['ide-release', '--seconds', '200', '--owner', 'other-5']);
    var R: TDLProcResult:= Env.Run(['ide-release', '--resume', '--all']);
    S:= Env.Status;
    FRec.Add('A5 --resume --all clears every hold', (R.ExitCode = 0) and S.Ok and not S.Held and (Length(S.Owners) = 0) and not TFile.Exists(Env.Mirror), 'rc=' + IntToStr(R.ExitCode) + ' ' + S.Det);

    // A6 an owner name that is not a plain token is refused, and writes nothing; the positive control accepts a valid one
    Env.ClearHolds;
    R:= Env.Run(['ide-release', '--seconds', '60', '--owner', '..\evil']);
    FRec.Add('A6 an invalid --owner is refused', (R.ExitCode <> 0) and not TFile.Exists(Env.Mirror), 'rc=' + IntToStr(R.ExitCode));
    R:= Env.Run(['ide-release', '--seconds', '60', '--owner', 'ok_name.7']);
    FRec.Add('A6 positive control: a valid --owner is accepted', (R.ExitCode = 0) and TFile.Exists(Env.Mirror), 'rc=' + IntToStr(R.ExitCode));

    // A7 a reader with the bare file open must not leave a stale hold
    Env.ClearHolds;
    Env.Run(['ide-release', '--seconds', '300', '--owner', 'hold-7']);
    R:= Env.RunWhileReaderHolds(['ide-release', '--resume', '--owner', 'hold-7'], 600);  // dl:ok large-magic-number@e760, magic-literal@e760 -- REVIEWED 2026-12-09 DTEST4F: expected value or timeout copied from the runner check
    S:= Env.Status;
    FRec.Add('A7 a resume while a reader holds the bare file briefly retries and lands', (R.ExitCode = 0) and S.Ok and not S.Held and (Length(S.Owners) = 0), 'rc=' + IntToStr(R.ExitCode) + ' ' + S.Det);
    Env.ClearHolds;
    Env.Run(['ide-release', '--seconds', '300', '--owner', 'hold-7']);
    R:= Env.RunWhileReaderHolds(['ide-release', '--resume', '--owner', 'hold-7'], 4000);  // dl:ok large-magic-number@97d0, magic-literal@97d0 -- REVIEWED 2026-12-09 DTEST4F: expected value or timeout copied from the runner check
    FRec.Add('A7 a resume blocked past its retries reports failure', R.ExitCode <> 0, 'rc=' + IntToStr(R.ExitCode));
    S:= Env.Status;
    FRec.Add('A7 after the failed resume the owner still holds (nothing half-applied)', S.Ok and S.Has('hold-7') and not S.Has('unowned'), string.Join(',', S.Owners));
    R:= Env.Run(['ide-release', '--resume', '--owner', 'hold-7']);
    S:= Env.Status;
    FRec.Add('A7 the retried resume clears the hold (no unowned adoption)', (R.ExitCode = 0) and S.Ok and not S.Held and (Length(S.Owners) = 0) and not TFile.Exists(Env.Mirror), 'rc=' + IntToStr(R.ExitCode) + ' ' + S.Det);

    // A8 an owner SHORTENING its own longest hold while a reader blocks the bare file past the retries
    Env.ClearHolds;
    Env.Run(['ide-release', '--seconds', '300', '--owner', 'hold-8']);
    R:= Env.RunWhileReaderHolds(['ide-release', '--seconds', '60', '--owner', 'hold-8'], 4000);  // dl:ok large-magic-number@62c6, magic-literal@62c6 -- REVIEWED 2026-12-09 DTEST4F: expected value or timeout copied from the runner check
    FRec.Add('A8 a shortening hold blocked past its retries reports failure', R.ExitCode <> 0, 'rc=' + IntToStr(R.ExitCode));
    S:= Env.Status;
    FRec.Add('A8 after the failed shortening the owner holds its OLD deadline, nothing unowned', S.Ok and S.Has('hold-8') and not S.Has('unowned') and (S.Left >= 250), S.Det);  // dl:ok large-magic-number@38bc, magic-literal@38bc -- REVIEWED 2026-12-09 DTEST4F: expected value or timeout copied from the runner check
    R:= Env.Run(['ide-release', '--seconds', '60', '--owner', 'hold-8']);
    S:= Env.Status;
    FRec.Add('A8 the retried shortening lands: one owner, the short deadline, in the bare file too', (R.ExitCode = 0) and S.Ok and (Length(S.Owners) = 1) and (S.Left <= 60) and (Env.MirrorDeadline - Env.NowEpoch <= 60), 'rc=' + IntToStr(R.ExitCode) + ' ' + S.Det);  // dl:ok magic-literal@eec1 -- REVIEWED 2026-12-09 DTEST4F: expected value or timeout copied from the runner check
    // A8b a LENGTHENING hold blocked the same way also fails, and leaves no unowned hold either
    Env.Run(['ide-release', '--resume', '--all']);
    Env.Run(['ide-release', '--seconds', '60', '--owner', 'hold-8']);
    R:= Env.RunWhileReaderHolds(['ide-release', '--seconds', '300', '--owner', 'hold-8'], 4000);  // dl:ok large-magic-number@03dc, magic-literal@03dc -- REVIEWED 2026-12-09 DTEST4F: expected value or timeout copied from the runner check
    S:= Env.Status;
    FRec.Add('A8b a blocked lengthening fails and adopts nothing', (R.ExitCode <> 0) and S.Ok and S.Has('hold-8') and not S.Has('unowned'), 'rc=' + IntToStr(R.ExitCode) + ' ' + S.Det);

    // part B: stage-engine.ps1 resumes only the hold it wrote (behaviour)
    var Stager: string:= TDLPaths.Repo('build\stage-engine.ps1');
    var FreshDir: string:= TPath.Combine(Env.Work, 'fresh');
    Env.NewEngineDir(FreshDir, True);
    var Fresh: string:= TPath.Combine(FreshDir, 'drag-lint.exe');
    // Mutant: the same stager with its resume CALL deleted (the function definition stays).
    var MutantDir: string:= TPath.Combine(Env.Work, 'mutant\build');
    TDirectory.CreateDirectory(MutantDir);
    var Mutant: string:= TPath.Combine(MutantDir, 'stage-engine.ps1');
    var StText: string:= TFile.ReadAllText(Stager);
    var MText: string:= TRegEx.Replace(StText, '^\s*Resume-EngineHold\s*$', '', [roMultiLine]);
    TFile.WriteAllText(Mutant, MText, TUTF8Encoding.Create(False));
    FRec.Add('B0 the mutant differs from the stager (a resume call line was deleted)', MText <> StText);

    // B1 no hold before: the stage leaves none behind
    Env.ClearHolds;
    var B: TStageResult:= Env.RecoveryStage(Stager, Fresh);
    FRec.Add('B1 the recovery path ran and staged', B.Recovered and B.Staged, TRegEx.Replace(B.Out, '\s+', ' '));
    S:= Env.Status;
    FRec.Add('B1 no hold is left after a successful recovery', S.Ok and not S.Held and (Length(S.Owners) = 0), S.Det);

    // B2 another owner's hold (a re-parse) survives the stage
    Env.ClearHolds;
    Env.Run(['ide-release', '--seconds', '900', '--owner', 'reparse-b2']);
    B:= Env.RecoveryStage(Stager, Fresh);
    S:= Env.Status;
    FRec.Add('B2 the recovery path ran', B.Recovered);
    FRec.Add('B2 the re-parse''s hold survives the stage''s resume', S.Ok and S.Held and (S.Left >= 800) and S.Has('reparse-b2'), S.Det);  // dl:ok large-magic-number@ed0a, magic-literal@ed0a -- REVIEWED 2026-12-09 DTEST4F: expected value or timeout copied from the runner check
    var Others: Integer:= 0;
    for var O: string in S.Owners do
      if not SameText(O, 'reparse-b2') then
        Inc(Others);
    FRec.Add('B2 and the stage left no hold of its own', Others = 0, string.Join(',', S.Owners));

    // B3 a 1.58 hold (the owner's `ide-release --seconds 900` from an old engine) survives the stage
    Env.ClearHolds;
    Env.WriteLegacyHold(900);  // dl:ok large-magic-number@7c93, magic-literal@7c93 -- REVIEWED 2026-12-09 DTEST4F: expected value or timeout copied from the runner check
    B:= Env.RecoveryStage(Stager, Fresh);
    S:= Env.Status;
    FRec.Add('B3 the recovery path ran', B.Recovered);
    FRec.Add('B3 a 1.58 hold survives the stage', S.Ok and S.Held and (S.Left >= 800), S.Det);  // dl:ok large-magic-number@169e, magic-literal@169e -- REVIEWED 2026-12-09 DTEST4F: expected value or timeout copied from the runner check

    // B4 positive control: with the resume call deleted, the stage's hold is left behind -- B1 can fail
    Env.ClearHolds;
    B:= Env.RecoveryStage(Mutant, Fresh);
    S:= Env.Status;
    FRec.Add('B4 positive control: the mutant ran the recovery path', B.Recovered);
    FRec.Add('B4 positive control: without the resume call a hold is left behind', S.Ok and S.Held, S.Det);
  finally
    SetEnvironmentVariable('LOCALAPPDATA', PChar(SavedLocal));
    Env.Free;
    Fx.Free;
  end;
end;

procedure TDLT4fs19HoldOwnersTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs19HoldOwnersTest.T1S19HoldOwnersCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S19HoldOwnersCheck', ['A1 two owned holds are written', 'A1 build-1''s resume leaves reparse-1''s hold', 'A1 the last owner resumes: not held, no bare file left',
    'A2 a 1.58 hold survives an owned hold and its resume', 'A2 status names it the unowned hold', 'A3 the bare file is one deadline, the longest live one',
    'A3 after the owner resumes, the shorter 1.58 hold is still there', 'A4 a bare --resume leaves an owned hold', 'A4 and the bare file now carries the owned deadline',
    'A5 --resume --all clears every hold', 'A6 an invalid --owner is refused', 'A6 positive control: a valid --owner is accepted',
    'A7 a resume while a reader holds the bare file briefly retries and lands', 'A7 a resume blocked past its retries reports failure',
    'A7 after the failed resume the owner still holds (nothing half-applied)', 'A7 the retried resume clears the hold (no unowned adoption)',
    'A8 a shortening hold blocked past its retries reports failure', 'A8 after the failed shortening the owner holds its OLD deadline, nothing unowned',
    'A8 the retried shortening lands: one owner, the short deadline, in the bare file too', 'A8b a blocked lengthening fails and adopts nothing',
    'B0 the mutant differs from the stager (a resume call line was deleted)', 'B1 the recovery path ran and staged', 'B1 no hold is left after a successful recovery',
    'B2 the recovery path ran', 'B2 the re-parse''s hold survives the stage''s resume', 'B2 and the stage left no hold of its own',
    'B3 the recovery path ran', 'B3 a 1.58 hold survives the stage', 'B4 positive control: the mutant ran the recovery path',
    'B4 positive control: without the resume call a hold is left behind']);
  TDUnitX.RegisterTestFixture(TDLT4fs19HoldOwnersTest);

end.
