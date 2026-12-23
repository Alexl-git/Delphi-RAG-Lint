unit DLT.T4bs1.CyclefixCancel;

/// <summary>Twin of run_cyclefix_cancel.ps1 (lane X-BT, owner ruling 2026-10-26): an IDE cycle-fix run has no time limit, so Cancel is the only way to stop one and Cancel must never hard-kill the engine in the middle of an --apply. (c) `drag-lint shutdown --db` while `cycles --fix --apply` is parked in its after-build: the edits were on disk, every .BCK backup holds the pre-run bytes, the engine exits 1 within 60 s, says "cancelled -- rolled back", restores every source byte-identically, leaves the tree as before and kills its own parked build; (c-text) the text document of a cancelled run says refused, never mechanical; (t) `--build-timeout 3` on a build that never finishes refuses with build-timeout and writes nothing; (v) a --build-timeout that is not a whole number of seconds exits 2 and names the flag.</summary>
/// <remarks>One test per Check of the runner (same names). The build environment is a FAKE rsvars.bat (--rsvars) that calls the real one and then, only when a .BCK backup exists in the project folder, marks `after-started.flag` and parks in a 300-second ping -- so the cancel lands in the after-build by construction, not by timing. The parked ping is a private copy of ping.exe with a unique name (the runner matched a unique loopback address on the command line; a unique image name is the same identity without reading command lines), found and killed through a process snapshot. The engine run is a live child (TDLAsyncProcess); `shutdown` is a second spawn. One scratch copy of the platform library is passed as --library-db (the runner copies it per run). No dcc gate slot is held: the fake rsvars parks before any compiler starts. Category t4bs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_cancel.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs1')]
  TDLT4bs1CyclefixCancelTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs every arm once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1CyclefixCancelCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.StrUtils,
  System.RegularExpressions,
  System.JSON,
  System.Generics.Collections,
  Winapi.Windows,
  Winapi.TlHelp32,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4bs1.Common,
  DLT.T4bs1.CyclefixApply;

const
  RSVARS = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat';  // dl:ok hardcoded-absolute-path@5c05 -- REVIEWED 2026-12-23 LINTSWEEP24: the runner own default path (RAD Studio 37.0 / platform library), read-only; an env override exists where the runner had one
  SRC_EXT: array[0..2] of string = ('.pas', '.dpr', '.dproj');

var
  GParkName: string;

/// <summary>Number of live processes whose image is the parked-ping copy.</summary>
function ParkedCount: Integer;
begin
  Result:= 0;
  var Snap: THandle:= CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if Snap = INVALID_HANDLE_VALUE then
    Exit;
  try
    var Pe: TProcessEntry32;
    Pe.dwSize:= SizeOf(Pe);
    var Ok: Boolean:= Process32First(Snap, Pe);
    while Ok do
    begin
      if SameText(Pe.szExeFile, GParkName) then
        Inc(Result);
      Ok:= Process32Next(Snap, Pe);
    end;
  finally
    CloseHandle(Snap);
  end;
end;

/// <summary>Kills every parked-ping copy (the runner's Stop-Parked).</summary>
procedure StopParked;
begin
  var Snap: THandle:= CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if Snap = INVALID_HANDLE_VALUE then
    Exit;
  try
    var Pe: TProcessEntry32;
    Pe.dwSize:= SizeOf(Pe);
    var Ok: Boolean:= Process32First(Snap, Pe);
    while Ok do
    begin
      if SameText(Pe.szExeFile, GParkName) then
      begin
        var H: THandle:= OpenProcess(PROCESS_TERMINATE, False, Pe.th32ProcessID);
        if H <> 0 then
        begin
          TerminateProcess(H, 1);
          CloseHandle(H);
        end;
      end;
      Ok:= Process32Next(Snap, Pe);
    end;
  finally
    CloseHandle(Snap);
  end;
end;

/// <summary>Polls a condition every 250 ms for at most pSeconds.</summary>
/// <param name="pCond">The condition.</param>
/// <param name="pSeconds">The budget.</param>
/// <returns>True when the condition held within the budget.</returns>
function WaitFor(const pCond: TFunc<Boolean>; pSeconds: Integer): Boolean;
begin
  var Stop: UInt64:= GetTickCount64 + UInt64(pSeconds) * 1000;  // dl:ok magic-literal@0308 -- REVIEWED 2026-12-23 LINTSWEEP24: PS24-01: ms per second
  while GetTickCount64 < Stop do
  begin
    if pCond() then
      Exit(True);
    Sleep(250);  // dl:ok magic-literal@72ce, large-magic-number@72ce -- REVIEWED 2026-12-23 LINTSWEEP24: PS24-01: poll interval copied from the runner Wait-For; REVIEWED 2026-12-23 LINTSWEEP24: test twin: limit/size/code-page literal copied from the runner check, used once
  end;
  Result:= pCond();
end;

/// <summary>The runner's New-FakeRsvars: writes the bat.</summary>
/// <param name="pFx">The scratch folder.</param>
/// <param name="pTag">Case tag.</param>
/// <param name="pProj">Project folder whose .BCK backups mark the after-build.</param>
/// <param name="pAfter">True: park only once a .BCK backup exists; False: park at once.</param>
/// <param name="pFlag">Receives the flag file written when the bat parks.</param>
/// <returns>The bat path.</returns>
function NewFakeRsvars(pFx: TC4Fx; const pTag, pProj: string; pAfter: Boolean; out pFlag: string): string;  // dl:ok boolean-flag-parameter@ef3a -- REVIEWED 2026-12-23 LINTSWEEP24: PS24-01: mirrors the runner New-FakeRsvars -When switch
begin
  pFlag:= pFx.P(pTag + '-after-started.flag');
  Result:= pFx.P(pTag + '-rsvars.bat');
  var L: string:= '@echo off'#13#10'call "' + RSVARS + '"'#13#10;
  if pAfter then
    L:= L + 'if not exist "' + pProj + '\*.BCK*" goto :eof'#13#10;
  L:= L + 'echo.> "' + pFlag + '"'#13#10'"' + pFx.P(GParkName) + '" -n 300 127.0.0.1 > nul'#13#10;
  TFile.WriteAllText(Result, L, TEncoding.ASCII);
end;

/// <summary>Starts `cycles --fix` as a live child.</summary>
/// <param name="pFx">The scratch folder.</param>
/// <param name="pD">The copy.</param>
/// <param name="pExtra">Extra arguments.</param>
/// <param name="pFormat">json or text.</param>
/// <returns>The running child; the caller frees it.</returns>
function StartFix(pFx: TC4Fx; const pLib: string; const pD: TCfaDemo; const pExtra: array of string; const pFormat: string): TDLAsyncProcess;
begin
  var A: TArray<string>:= ['cycles', '--fix', '--project', pD.Dproj, '--db', pD.Db, '--library-db', pLib, '--format', pFormat];
  for var S: string in pExtra do
    A:= A + [S];
  Result:= TDLAsyncProcess.Start(TT3.Exe, A, pFx.Work);
end;

/// <summary>`drag-lint shutdown --db &lt;db&gt; --wait 60` (the stand-down request).</summary>
/// <param name="pFx">The scratch folder.</param>
/// <param name="pDb">The run's index.</param>
/// <returns>stdout and stderr.</returns>
function StandDown(pFx: TC4Fx; const pDb: string): string;
begin
  Result:= TDLProcess.Run(TT3.Exe, ['shutdown', '--db', pDb, '--wait', '60'], pFx.Work, 120000).Both;  // dl:ok magic-literal@5b3e, large-magic-number@5b3e -- REVIEWED 2026-12-23 LINTSWEEP24: PS24-01: runner value; REVIEWED 2026-12-23 LINTSWEEP24: test twin: limit/size/code-page literal copied from the runner check, used once
end;

procedure TDLT4bs1CyclefixCancelTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs1cancel');
  var Cf: TCfa:= TCfa.Create(Fx);
  GParkName:= 'dlpark' + IntToStr(GetCurrentProcessId) + '.exe';
  TFile.Copy(TPath.Combine(GetEnvironmentVariable('SystemRoot'), 'System32\PING.EXE'), Fx.P(GParkName), True);
  var Run: TDLAsyncProcess:= nil;
  try
    // (c) cancel during the after-build
    var C: TCfaDemo:= Cf.NewDemo('c');
    FRec.Add('setup: demo indexed', TFile.Exists(C.Db));
    var Before: string:= TCfa.TreeHash(C.Proj);
    var SrcBefore: TDictionary<string, string>:= TDictionary<string, string>.Create;
    try
      for var F: string in TDirectory.GetFiles(C.Proj) do
        if MatchText(LowerCase(TPath.GetExtension(F)), SRC_EXT) then
          SrcBefore.Add(TPath.GetFileName(F), TCfa.Sha(F));
      var Flag: string;
      var Bat: string:= NewFakeRsvars(Fx, 'c', C.Proj, True, Flag);
      Run:= StartFix(Fx, Cf.LibraryPath, C, ['--unit', 'demogageport', '--apply', '--build-timeout', '600', '--rsvars', Bat], 'json');
      var Pk: Boolean:= WaitFor(function: Boolean begin Result:= TFile.Exists(Flag) or not Run.Running end, 240);  // dl:ok magic-literal@ca98, large-magic-number@ca98 -- REVIEWED 2026-12-23 LINTSWEEP24: PS24-01: runner budget; REVIEWED 2026-12-23 LINTSWEEP24: test twin: limit/size/code-page literal copied from the runner check, used once
      FRec.Add('setup: the after-build parked (the run reached it)', Pk and TFile.Exists(Flag) and Run.Running, 'running=' + BoolToStr(Run.Running, True) + ' ' + Run.StdOutSoFar + Run.StdErrSoFar);
      var Bck: TArray<string>:= TCfa.Backups(C.Proj);
      var Changed: Integer:= 0;
      for var K: string in SrcBefore.Keys do
        if TFile.Exists(TPath.Combine(C.Proj, K)) and (TCfa.Sha(TPath.Combine(C.Proj, K)) <> SrcBefore[K]) then
          Inc(Changed);
      FRec.Add('c1 the edits are on disk when the cancel is sent (mid-apply)', (Length(Bck) > 0) and (Changed > 0), 'backups=' + IntToStr(Length(Bck)) + ' changed=' + IntToStr(Changed));
      var BckSha: TDictionary<string, string>:= TDictionary<string, string>.Create;
      try
        for var B: string in Bck do
          BckSha.AddOrSetValue(TRegEx.Replace(TPath.GetFileName(B), '\.BCK\d+$', ''), TCfa.Sha(B));  // dl:ok regex-created-in-loop@9b15 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: TRegEx class call over a short fixture or child-output text, as the runner did; a cached TRegEx buys nothing measurable in a test
        var Bad: string:= '';
        for var K: string in BckSha.Keys do
          if not SrcBefore.ContainsKey(K) or (BckSha[K] <> SrcBefore[K]) then
            Bad:= Bad + K + ',';  // dl:ok concat-in-loop@d4be -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: builds a short fixture or diagnostic string from a handful of items
        FRec.Add('c2 every backup holds the pre-run bytes of its source', (BckSha.Count > 0) and (Bad = ''), 'mismatch: ' + Bad);
        var Sd: string:= StandDown(Fx, C.Db);
        var Ex: Boolean:= WaitFor(function: Boolean begin Result:= not Run.Running end, 60);  // dl:ok magic-literal@5a8e -- REVIEWED 2026-12-23 LINTSWEEP24: PS24-01: runner budget
        var Secs: Int64:= Run.ElapsedMs div 1000;  // dl:ok magic-literal@da2c -- REVIEWED 2026-12-23 LINTSWEEP24: PS24-01: ms per second
        if not Ex then
          Run.Kill;
        var Text: string:= Run.StdOutSoFar;
        FRec.Add('c3 the engine exits 1 within 60 s of the stand-down request', Ex and (Run.ExitCode = 1), 'exited=' + BoolToStr(Ex, True) + ' exit=' + IntToStr(Run.ExitCode) + ' after ' + IntToStr(Secs) + ' s; shutdown said: ' + Sd + '; stderr: ' + Run.StdErrSoFar);
        FRec.Add('c4 its document says "cancelled -- rolled back"', Text.Contains('cancelled -- rolled back'), Text);
        var Differ: string:= '';
        for var K: string in BckSha.Keys do
          if not TFile.Exists(TPath.Combine(C.Proj, K)) or (TCfa.Sha(TPath.Combine(C.Proj, K)) <> BckSha[K]) then
            Differ:= Differ + K + ',';  // dl:ok concat-in-loop@80a6 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: builds a short fixture or diagnostic string from a handful of items
        FRec.Add('c5 every source is byte-identical to its backup (as captured mid-run)', (BckSha.Count > 0) and (Differ = ''), 'differ: ' + Differ);
        FRec.Add('c6 the tree is byte-identical to before (no new leaf, no .BCK, no recovery.txt)', TCfa.TreeHash(C.Proj) = Before, TCfa.TreeHash(C.Proj));
        FRec.Add('c7 the parked build is gone (the engine killed its own build tree)', ParkedCount = 0, 'still alive: ' + IntToStr(ParkedCount));
      finally
        BckSha.Free;
      end;
    finally
      SrcBefore.Free;
    end;
    FreeAndNil(Run);
    StopParked;

    // (c-text) the text verdict of a cancelled run
    var CT: TCfaDemo:= Cf.NewDemo('ct');
    var FlagCT: string;
    var BatCT: string:= NewFakeRsvars(Fx, 'ct', CT.Proj, True, FlagCT);
    Run:= StartFix(Fx, Cf.LibraryPath, CT, ['--unit', 'demogageport', '--apply', '--build-timeout', '600', '--rsvars', BatCT], 'text');
    var PkCT: Boolean:= WaitFor(function: Boolean begin Result:= TFile.Exists(FlagCT) or not Run.Running end, 240);  // dl:ok magic-literal@768b, large-magic-number@768b -- REVIEWED 2026-12-23 LINTSWEEP24: PS24-01: runner budget; REVIEWED 2026-12-23 LINTSWEEP24: test twin: limit/size/code-page literal copied from the runner check, used once
    FRec.Add('setup: the text run reached the after-build', PkCT and TFile.Exists(FlagCT));
    StandDown(Fx, CT.Db);
    if not WaitFor(function: Boolean begin Result:= not Run.Running end, 60) then  // dl:ok magic-literal@d872 -- REVIEWED 2026-12-23 LINTSWEEP24: PS24-01: runner budget
      Run.Kill;
    var TextCT: string:= Run.StdOutSoFar;
    FRec.Add('c8 positive: the text says cancelled -- rolled back', TextCT.Contains('cancelled -- rolled back'), TextCT);
    FRec.Add('c9 its verdict line is refused', TT4.Rx(TextCT, '(?m)^Verdict: refused'), TextCT);
    FRec.Add('c10 no line says Verdict: mechanical', not TextCT.Contains('Verdict: mechanical'), TextCT);
    FreeAndNil(Run);
    StopParked;

    // (t) --build-timeout 3 on a build that never finishes
    var T: TCfaDemo:= Cf.NewDemo('t');
    var BeforeT: string:= TCfa.TreeHash(T.Proj);
    var FlagT: string;
    var BatT: string:= NewFakeRsvars(Fx, 't', T.Proj, False, FlagT);
    Run:= StartFix(Fx, Cf.LibraryPath, T, ['--unit', 'demogageport', '--apply', '--build-timeout', '3', '--rsvars', BatT], 'json');
    var ExT: Boolean:= WaitFor(function: Boolean begin Result:= not Run.Running end, 60);  // dl:ok magic-literal@4565 -- REVIEWED 2026-12-23 LINTSWEEP24: PS24-01: runner budget
    if not ExT then
      Run.Kill;
    var KindT: string:= '';
    var OutT: string:= Run.StdOutSoFar;
    var Bx: Integer:= OutT.IndexOf('{');
    if Bx >= 0 then
    begin
      var Jt: TJSONValue:= TJSONObject.ParseJSONValue(OutT.Substring(Bx));
      try
        if Assigned(Jt) then
          KindT:= (if Jt.FindValue('refusals[0].kind') is TJSONString then TJSONString(Jt.FindValue('refusals[0].kind')).Value else '');
      finally
        Jt.Free;
      end;
    end;
    FRec.Add('t1 exit 1 with refusal build-timeout within 60 s', ExT and (Run.ExitCode = 1) and (KindT = 'build-timeout'), 'exited=' + BoolToStr(ExT, True) + ' exit=' + IntToStr(Run.ExitCode) + ' kind=' + KindT + ' ' + OutT + Run.StdErrSoFar);
    FRec.Add('t2 nothing written', TCfa.TreeHash(T.Proj) = BeforeT);
    FreeAndNil(Run);
    StopParked;

    // (v) a bad value
    var V: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['cycles', '--fix', '--project', T.Dproj, '--db', T.Db, '--library-db', Cf.LibraryPath, '--build-timeout', '2m'], Fx.Work, 120000);  // dl:ok magic-literal@986a, large-magic-number@986a -- REVIEWED 2026-12-23 LINTSWEEP24: PS24-01: runner value; REVIEWED 2026-12-23 LINTSWEEP24: test twin: limit/size/code-page literal copied from the runner check, used once
    FRec.Add('v1 exit 2 and the message names --build-timeout', (V.ExitCode = 2) and V.Both.Contains('--build-timeout'), 'exit=' + IntToStr(V.ExitCode) + ' ' + V.Both);
  finally
    StopParked;
    Run.Free;
    Cf.Free;
    Fx.Free;
  end;
end;

procedure TDLT4bs1CyclefixCancelTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs1CyclefixCancelTest.T1CyclefixCancelCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CyclefixCancelCheck', ['setup: demo indexed', 'setup: the after-build parked (the run reached it)',
    'c1 the edits are on disk when the cancel is sent (mid-apply)', 'c2 every backup holds the pre-run bytes of its source',
    'c3 the engine exits 1 within 60 s of the stand-down request', 'c4 its document says "cancelled -- rolled back"',
    'c5 every source is byte-identical to its backup (as captured mid-run)', 'c6 the tree is byte-identical to before (no new leaf, no .BCK, no recovery.txt)',
    'c7 the parked build is gone (the engine killed its own build tree)', 'setup: the text run reached the after-build',
    'c8 positive: the text says cancelled -- rolled back', 'c9 its verdict line is refused', 'c10 no line says Verdict: mechanical',
    't1 exit 1 with refusal build-timeout within 60 s', 't2 nothing written', 'v1 exit 2 and the message names --build-timeout']);
  TDUnitX.RegisterTestFixture(TDLT4bs1CyclefixCancelTest);

end.
