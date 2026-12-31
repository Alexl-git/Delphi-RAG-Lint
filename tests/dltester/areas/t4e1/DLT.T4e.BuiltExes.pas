unit DLT.T4e.BuiltExes;

/// <summary>The ONE way a DLTester unit gets a program that is built from this checkout: checked and rebuilt under a named mutex, so two shards never build the same program at the same time.</summary>
/// <remarks>Eight GUI areas each ran build\build_dl_console.bat themselves: two shards wrote the same dcu folder and the same exe, or the linker met an
/// exe that another shard had started. Lock order: the mutex of the program, then the gate of DLT.T4e.Dcc.</remarks>

interface

uses
  System.SysUtils,
  DLT.Process;

/// <summary>Makes a built file current, with one build however many processes or threads ask at the same time.</summary>
/// <param name="pName">Name of the program; with pRepo it makes the mutex name.</param>
/// <param name="pRepo">Root of the checkout.</param>
/// <param name="pExe">The file the build writes.</param>
/// <param name="pStale">Why the file may not be used as it is; '' when it is current. Called under the mutex: the linker creates the file before it is complete.</param>
/// <param name="pBuild">Builds the file; returns '' or why it failed.</param>
/// <returns>pExe.</returns>
/// <exception cref="EFileNotFoundException">The build failed, or another process held the mutex for longer than the wait limit.</exception>
function EnsureBuilt(const pName, pRepo, pExe: string; const pStale, pBuild: TFunc<string>): string;

/// <summary>dl-console.exe of this checkout (Win64 Debug): the one DLBattery.exe prepare built (DL_CONSOLE_PREBUILT=1), else built with build\build_dl_console.bat when it is stale (TDLBProgram.Stale).</summary>
/// <returns>The path of the exe.</returns>
/// <exception cref="EFileNotFoundException">The build failed.</exception>
/// <exception cref="ET4eDcc">The compiler gate could not be entered.</exception>
function DlConsoleExe: string;

/// <summary>drag-lint-view.exe of this checkout (Win64 Debug): the prebuilt one (DL_VIEW_HOST_PREBUILT=1), else built with build\build_view_host.bat when it is stale.</summary>
/// <returns>The path of the exe.</returns>
/// <exception cref="EFileNotFoundException">The build failed.</exception>
/// <exception cref="ET4eDcc">The compiler gate could not be entered.</exception>
function ViewHostExe: string;

/// <summary>DLBattery.exe of this checkout, built with tests\dltester\battery\build_dlbattery.bat when missing or older than its sources.</summary>
/// <returns>The path of the exe.</returns>
/// <exception cref="EFileNotFoundException">The build failed; it does when the stale exe itself runs these tests.</exception>
/// <exception cref="ET4eDcc">The compiler gate could not be entered.</exception>
function DLBatteryExe: string;

/// <summary>Runs DLBattery.exe without the evidence files of the run this process belongs to.</summary>
/// <param name="pArgs">Arguments.</param>
/// <param name="pWorkDir">Working folder; '' = this process's.</param>
/// <param name="pTimeoutMs">Hard limit.</param>
/// <returns>Exit code and output.</returns>
/// <remarks>A nested full run adds its lines to the evidence file it is told to write; in an exe-mode battery that would be the outer run's.</remarks>
function RunDLBattery(const pArgs: array of string; const pWorkDir: string; pTimeoutMs: Cardinal): TDLProcResult;

implementation

uses
  Winapi.Windows,
  System.Hash,
  System.IOUtils,
  DLB.Programs,
  DLT.Paths,
  DLT.T4e.Dcc;

const
  WAIT_LIMIT_MS = 1_500_000; // the gate budget (10 min) and one build (15 min) of the holder
  BATTERY_DIR = 'tests\dltester\battery';
  { not DLTESTER_RESULTS: the logger has pointed it at a file for children, without it the inner run takes the default file, which can be that of this run }
  OUTER_RUN_VARS: array[0..1] of string = ('DLTESTER_P4_RESULTS', 'DLTESTER_AREAREG_REPORT');

function EnsureBuilt(const pName, pRepo, pExe: string; const pStale, pBuild: TFunc<string>): string;
begin
  Result:= pExe;
  var Mutex: THandle:= CreateMutex(nil, False, PChar('Global\DLTester.' + pName + '.' + THashSHA2.GetHashString(ExcludeTrailingPathDelimiter(pRepo).ToLower)));
  if Mutex = 0 then RaiseLastOSError;
  try
    var Wait: DWORD:= WaitForSingleObject(Mutex, WAIT_LIMIT_MS);
    if (Wait <> WAIT_OBJECT_0) and (Wait <> WAIT_ABANDONED) then
      raise EFileNotFoundException.CreateFmt('%s: another process holds the rebuild mutex of %s', [ExtractFileName(pExe), pRepo]);
    try
      var Reason: string:= pStale();
      if (Reason = '') and (Wait = WAIT_ABANDONED) then Reason:= Format('the last rebuild of %s was cut off: %s', [ExtractFileName(pExe), pExe]);
      if Reason = '' then Exit;
      var Why: string:= pBuild();
      if (Why = '') and not TFile.Exists(pExe) then Why:= 'the build wrote no exe';
      if Why <> '' then raise EFileNotFoundException.Create(Reason + '; the rebuild FAILED: ' + Why);
    finally
      ReleaseMutex(Mutex); // dl:ok ignored-must-use-result@34ce -- REVIEWED 2026-12-24 INTPS26: fails only for a thread that does not own the mutex, and this one does; a raise here would hide the build error
    end;
  finally
    CloseHandle(Mutex);
  end;
end;

{ Runs a build batch file of this checkout; '' when its exit code and its text say that it worked, else its output. }
function BatError(const pBatRel, pDone: string): string;
begin
  var R: TDLProcResult:= TT4eDcc.RunRepoBat(TDLPaths.Repo(pBatRel), []);
  Result:= if (R.ExitCode = 0) and TT4eDcc.BuildOk(R.Both, [pDone], '\[dcc\w*\] Error|: error ') then '' else pBatRel + sLineBreak + R.Both;
end;

{ A window program: every shard gets the exe that prepare built, and only a run without prepare builds one itself. }
function ProgramExe(const pProgram: TDLBProgram): string;
begin
  var P: TDLBProgram:= pProgram;
  var Root: string:= TDLPaths.RepoRoot;
  if P.Prebuilt(Root) then Exit(P.Path(Root));
  Result:= EnsureBuilt(P.Name, Root, P.Path(Root),
    function: string
    begin
      Result:= if GetEnvironmentVariable('DLTESTER_T4E_REBUILD') = '1' then 'DLTESTER_T4E_REBUILD=1' else P.Stale(Root);
    end,
    function: string
    begin
      Result:= BatError(P.Bat, P.Done);
    end);
end;

function DlConsoleExe: string;
begin
  Result:= ProgramExe(TDLBProgram.Console);
end;

function ViewHostExe: string;
begin
  Result:= ProgramExe(TDLBProgram.ViewHost);
end;

function DLBatteryExe: string;
begin
  var Exe: string:= TDLPaths.Repo(BATTERY_DIR + '\Win64\Debug\DLBattery.exe');
  Result:= EnsureBuilt('DLBattery', TDLPaths.RepoRoot, Exe,
    function: string
    begin
      Result:= if TT4eDcc.Fresh(Exe, TDLPaths.Repo(BATTERY_DIR + '\build_dlbattery.bat'), [TDLPaths.Repo(BATTERY_DIR)]) then '' else 'DLBattery.exe is missing or older than its sources';
    end,
    function: string
    begin
      Result:= BatError(BATTERY_DIR + '\build_dlbattery.bat', 'BUILD_EXITCODE=0');
    end);
end;
function RunDLBattery(const pArgs: array of string; const pWorkDir: string; pTimeoutMs: Cardinal): TDLProcResult;
begin
  var Exe: string:= DLBatteryExe;
  var Saved: TArray<string>:= nil;
  for var V: string in OUTER_RUN_VARS do
  begin
    Saved:= Saved + [GetEnvironmentVariable(V)];
    SetEnvironmentVariable(PChar(V), nil);
  end;
  try
    Result:= TDLProcess.Run(Exe, pArgs, pWorkDir, pTimeoutMs);
  finally
    for var I: Integer:= 0 to High(OUTER_RUN_VARS) do
      SetEnvironmentVariable(PChar(OUTER_RUN_VARS[I]), if Saved[I] = '' then nil else PChar(Saved[I]));
  end;
end;

end.