unit DLT.T5as5.Common;

/// <summary>Shared helpers of the t5as5 twins (DTEST5A slice 5, 1.68: the runners the static scan marked BLOCKED -- dcc / msbuild,
/// library DB, stdio protocol). Holds the compiler gate every compiling t5as5 fixture goes through, the spawned lane engine,
/// `sql --json` over a spawned engine, and the fixture texts kept as data files in the area's fx folder.</summary>
/// <remarks>Compiler gate (DTEST5A S5 redesign 1, idea taken from DTEST4E DLT.T4e.Dcc): before a compile the caller waits in 60 s
/// steps while C:\TEMP\claude\watchdog\HOLD or C:\TEMP\claude\lanes\HOLD exists or 3 or more dcc32 / dcc64 / msbuild processes
/// run on the machine; after 30 minutes it raises ET5Gate "compiler gate timeout" (the test FAILS, it never compiles ungated).
/// Every compile writes into a TDLWorkDir folder, never into the tree. Children run through DLT.Process (Job Object, hard
/// timeout). Not thread-safe across fixtures that share a scratch folder; every call owns its handles.</remarks>

interface

uses
  System.SysUtils,
  DLT.Process,
  DLT.Json;

const
  /// <summary>The RAD Studio 37.0 environment script every compiling runner calls.</summary>
  T5_RSVARS = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat';  // dl:ok hardcoded-absolute-path@1d4c -- REVIEWED 2026-12-07 DTEST5A: machine paths the runners probe (RAD Studio rsvars, lane HOLD files)
  /// <summary>Most compiler processes the gate lets run on the machine at once (owner rule: max 3 builds).</summary>
  T5_MAX_BUILDS = 3;
  /// <summary>One gate wait step: 60 s.</summary>
  T5_GATE_STEP_MS = 60_000;
  /// <summary>Longest gate wait: 30 minutes.</summary>
  T5_GATE_CAP_MS = 1_800_000;
  /// <summary>Hard limit of one compile child: 15 minutes.</summary>
  T5_BUILD_TIMEOUT_MS = 900_000;

type
  /// <summary>Raised when the compiler gate does not open within T5_GATE_CAP_MS.</summary>
  ET5Gate = class(Exception);

  /// <summary>Static helpers of the t5as5 twins.</summary>
  T5S5 = class  // dl:ok high-response@216f -- REVIEWED 2026-12-07 DTEST5A: one harness / helper class per runner port; splitting it would break the 1:1 reading with the runner
  public
    /// <summary>Number of dcc32.exe / dcc64.exe / msbuild.exe processes running on this machine now.</summary>
    /// <returns>The count.</returns>
    class function BuildCount: Integer;
    /// <summary>Whether a lane HOLD file exists (watchdog or lanes HOLD).</summary>
    /// <returns>True while a HOLD is set.</returns>
    class function Held: Boolean;
    /// <summary>Waits in 60 s steps while a HOLD file exists or T5_MAX_BUILDS or more compilers run.</summary>
    /// <exception cref="ET5Gate">The gate did not open within 30 minutes ("compiler gate timeout").</exception>
    class procedure Gate;
    /// <summary>Whether RAD Studio is installed (rsvars.bat exists): the runners' "Needs dcc" probe.</summary>
    /// <returns>True when T5_RSVARS exists.</returns>
    class function HasDelphi: Boolean;
    /// <summary>Compiles one program with dcc32 or dcc64 under the gate, the runners' bat shape: rsvars, cd to the source
    /// folder, `dccNN -B -NU"&lt;out&gt;\dcu" -E"&lt;out&gt;\bin" &lt;switches&gt; &lt;dpr&gt;`, echo BUILD_EXITCODE.</summary>
    /// <param name="pSrcDir">Folder holding the program (the tree folder; nothing is written there).</param>
    /// <param name="pDpr">Program file name.</param>
    /// <param name="pCompiler">dcc32 or dcc64.</param>
    /// <param name="pOut">Scratch folder; bin\, dcu\ and the bat go here.</param>
    /// <param name="pSwitches">Extra switches written as is (e.g. "-NSSystem;Winapi").</param>
    /// <returns>Exit code and output; the output ends with BUILD_EXITCODE=n.</returns>
    /// <exception cref="ET5Gate">The gate did not open.</exception>
    class function Dcc(const pSrcDir, pDpr, pCompiler, pOut, pSwitches: string): TDLProcResult;
    /// <summary>Builds a .dproj with msbuild under the gate (rsvars + msbuild, the delphi-build recipe), extra /p: properties
    /// appended (e.g. the exe and dcu output folders, so nothing lands in the tree).</summary>
    /// <param name="pDproj">Absolute .dproj path.</param>
    /// <param name="pPlatform">Win32 or Win64.</param>
    /// <param name="pOut">Scratch folder for the bat.</param>
    /// <param name="pProps">Extra msbuild arguments, written as is.</param>
    /// <returns>Exit code and output; the output ends with BUILD_EXITCODE=n.</returns>
    /// <exception cref="ET5Gate">The gate did not open.</exception>
    class function MsBuild(const pDproj, pPlatform, pOut, pProps: string): TDLProcResult;
    /// <summary>Runs a child that itself starts the compiler (an engine verb with --rsvars / --compile-gate) while the gate is open.</summary>
    /// <param name="pArgs">Engine arguments.</param>
    /// <param name="pWork">Working folder.</param>
    /// <returns>The child's result.</returns>
    /// <exception cref="ET5Gate">The gate did not open.</exception>
    class function GatedEng(const pArgs: array of string; const pWork: string): TDLProcResult;
    /// <summary>Runs the lane engine (DLTESTER_ENGINE_EXE) as a fresh child process.</summary>
    /// <param name="pArgs">Engine arguments.</param>
    /// <param name="pWork">Working folder.</param>
    /// <returns>Exit code and output.</returns>
    class function Eng(const pArgs: array of string; const pWork: string): TDLProcResult;
    /// <summary>Runs `sql --db &lt;pDb&gt; --json --limit 1000 --query &lt;pQuery&gt;` on a spawned engine and parses the answer.</summary>
    /// <param name="pDb">Index DB.</param>
    /// <param name="pQuery">SELECT text.</param>
    /// <param name="pWork">Working folder.</param>
    /// <returns>Columns and rows (JSON null reads as '').</returns>
    class function Sql(const pDb, pQuery, pWork: string): TDLSqlResult;
    /// <summary>Absolute path of a fixture data file of the area (tests\dltester\areas\t5as5\fx\&lt;pName&gt;).</summary>
    /// <param name="pName">File name.</param>
    /// <returns>The path.</returns>
    class function Fx(const pName: string): string;
    /// <summary>Writes a fixture data file to a target as 7-bit ASCII with CRLF (the runners' WriteAscii of a here-string).</summary>
    /// <param name="pName">Fixture data file name.</param>
    /// <param name="pTarget">Target file; its folder is created.</param>
    class procedure PutFx(const pName, pTarget: string);
    /// <summary>Writes text as 7-bit ASCII with every line end normalised to CRLF; creates the folder.</summary>
    /// <param name="pTarget">Target file.</param>
    /// <param name="pText">Text with LF or CRLF line ends.</param>
    class procedure Put(const pTarget, pText: string);
    /// <summary>The fixture data text with CRLF line ends.</summary>
    /// <param name="pName">Fixture data file name.</param>
    /// <returns>The text.</returns>
    class function FxText(const pName: string): string;
    /// <summary>Runs an exe through cmd with stdin from a file and stdout / stderr into files (binary-safe), under a hard timeout.</summary>
    /// <param name="pExe">Executable.</param>
    /// <param name="pArgs">Arguments.</param>
    /// <param name="pStdIn">File fed as stdin; '' = no redirect.</param>
    /// <param name="pStdOut">File receiving stdout.</param>
    /// <param name="pStdErr">File receiving stderr.</param>
    /// <param name="pWork">Working folder.</param>
    /// <param name="pTimeoutMs">Hard limit.</param>
    /// <returns>The exit code (-1 on timeout).</returns>
    class function RunRedirected(const pExe: string; const pArgs: array of string; const pStdIn, pStdOut, pStdErr, pWork: string;
      pTimeoutMs: Cardinal): Integer;
    /// <summary>1-based line of the first line ending in "// " + marker (the runners' LineOfMarker).</summary>
    /// <param name="pText">Unit text.</param>
    /// <param name="pMarker">Marker.</param>
    /// <returns>The line; -1 when missing.</returns>
    class function MarkerLine(const pText, pMarker: string): Integer;
    /// <summary>The /// lines directly above the first line matching a regex (the runners' BlockAbove), joined by LF.</summary>
    /// <param name="pPath">Unit file.</param>
    /// <param name="pDeclRx">Declaration regex.</param>
    /// <returns>The block; '' when none.</returns>
    class function BlockAbove(const pPath, pDeclRx: string): string;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.TlHelp32,
  System.IOUtils,
  System.Diagnostics,
  System.RegularExpressions,
  DLT.Paths,
  DLT.WorkDir;

const
  HOLD_WATCHDOG = 'C:\TEMP\claude\watchdog\HOLD'; // dl-hyg:ok read-only existence probe of the lane HOLD files, nothing is written there  // dl:ok hardcoded-absolute-path@76a4 -- REVIEWED 2026-12-07 DTEST5A: machine paths the runners probe (RAD Studio rsvars, lane HOLD files)
  HOLD_LANES = 'C:\TEMP\claude\lanes\HOLD'; // dl-hyg:ok read-only existence probe of the lane HOLD files, nothing is written there  // dl:ok hardcoded-absolute-path@60a6 -- REVIEWED 2026-12-07 DTEST5A: machine paths the runners probe (RAD Studio rsvars, lane HOLD files)
  FX_DIR = 'tests\dltester\areas\t5as5\fx';
  SQL_LIMIT = '1000';

class function T5S5.BuildCount: Integer;
begin
  Result:= 0;
  var Snap: THandle:= CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if Snap = INVALID_HANDLE_VALUE then
    Exit;
  try
    var E: TProcessEntry32;
    E.dwSize:= SizeOf(E);
    if Process32First(Snap, E) then
      repeat
        var N: string:= LowerCase(string(E.szExeFile));
        if (N = 'dcc32.exe') or (N = 'dcc64.exe') or (N = 'msbuild.exe') then
          Inc(Result);
      until not Process32Next(Snap, E);
  finally
    CloseHandle(Snap);
  end;
end;

class function T5S5.Held: Boolean;
begin
  Result:= TFile.Exists(HOLD_WATCHDOG) or TFile.Exists(HOLD_LANES);
end;

class procedure T5S5.Gate;
begin
  var Watch: TStopwatch:= TStopwatch.StartNew;
  while Held or (BuildCount >= T5_MAX_BUILDS) do
  begin
    if Watch.ElapsedMilliseconds >= T5_GATE_CAP_MS then
      raise ET5Gate.Create('compiler gate timeout (HOLD file or 3+ dcc32/dcc64/msbuild for 30 min)');
    Sleep(T5_GATE_STEP_MS);
  end;
end;

class function T5S5.HasDelphi: Boolean;
begin
  Result:= TFile.Exists(T5_RSVARS);
end;

function RunBat(const pBat, pBody, pWork: string): TDLProcResult;
begin
  TFile.WriteAllText(pBat, '@echo off'#13#10'call "' + T5_RSVARS + '"'#13#10 + pBody + #13#10 +
    'echo BUILD_EXITCODE=%ERRORLEVEL%'#13#10, TEncoding.ASCII);
  T5S5.Gate;
  Result:= TDLProcess.Run('cmd.exe', ['/c', pBat], pWork, T5_BUILD_TIMEOUT_MS);
end;

class function T5S5.Dcc(const pSrcDir, pDpr, pCompiler, pOut, pSwitches: string): TDLProcResult;
begin
  TDirectory.CreateDirectory(TPath.Combine(pOut, 'bin'));
  TDirectory.CreateDirectory(TPath.Combine(pOut, 'dcu'));
  Result:= RunBat(TPath.Combine(pOut, 'build-' + pCompiler + '.bat'), 'cd /D "' + pSrcDir + '"'#13#10 + pCompiler +
    ' -B -NU"' + TPath.Combine(pOut, 'dcu') + '" -E"' + TPath.Combine(pOut, 'bin') + '" ' + pSwitches + ' ' + pDpr, pOut);
end;

class function T5S5.MsBuild(const pDproj, pPlatform, pOut, pProps: string): TDLProcResult;
begin
  TDirectory.CreateDirectory(pOut);
  Result:= RunBat(TPath.Combine(pOut, 'msbuild-' + pPlatform + '.bat'), 'cd /D "' + TPath.GetDirectoryName(pDproj) + '"'#13#10 +
    'msbuild /t:Build /p:Config=Debug /p:Platform=' + pPlatform + ' /v:minimal ' + pProps + ' "' + TPath.GetFileName(pDproj) + '"', pOut);
end;

class function T5S5.GatedEng(const pArgs: array of string; const pWork: string): TDLProcResult;
begin
  Gate;
  Result:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, pWork, T5_BUILD_TIMEOUT_MS);
end;

class function T5S5.Eng(const pArgs: array of string; const pWork: string): TDLProcResult;
begin
  Result:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, pWork);
end;

class function T5S5.Sql(const pDb, pQuery, pWork: string): TDLSqlResult;
begin
  Result:= TDLJson.Sql(Eng(['sql', '--db', pDb, '--json', '--limit', SQL_LIMIT, '--query', pQuery], pWork).StdOut);
end;

class function T5S5.Fx(const pName: string): string;
begin
  Result:= TDLPaths.Repo(TPath.Combine(FX_DIR, pName));
end;

class function T5S5.FxText(const pName: string): string;
begin
  Result:= TFile.ReadAllText(Fx(pName), TEncoding.ASCII).Replace(#13#10, #10).Replace(#10, #13#10);
end;

class procedure T5S5.Put(const pTarget, pText: string);  // dl:ok method-order@c10e -- REVIEWED 2026-12-07 DTEST5A: bodies grouped by role (compile gate, engine, fixture IO); declaration order follows the doc grouping
begin
  TDirectory.CreateDirectory(TPath.GetDirectoryName(pTarget));
  TFile.WriteAllText(pTarget, pText.Replace(#13#10, #10).Replace(#10, #13#10), TEncoding.ASCII);
end;

class procedure T5S5.PutFx(const pName, pTarget: string);
begin
  Put(pTarget, FxText(pName));
end;

class function T5S5.RunRedirected(const pExe: string; const pArgs: array of string; const pStdIn, pStdOut, pStdErr, pWork: string;
  pTimeoutMs: Cardinal): Integer;
begin
  var Cmd: string:= TDLProcess.QuoteArg(pExe);
  for var A: string in pArgs do
    Cmd:= Cmd + ' ' + TDLProcess.QuoteArg(A);
  if pStdIn <> '' then
    Cmd:= Cmd + ' < "' + pStdIn + '"';
  var Bat: string:= TPath.Combine(pWork, 'run-' + TDLWorkDir.UniqueTag + '.bat');
  TFile.WriteAllText(Bat, '@echo off'#13#10 + Cmd + ' > "' + pStdOut + '" 2> "' + pStdErr + '"'#13#10'exit /b %ERRORLEVEL%'#13#10,
    TEncoding.ASCII);
  Result:= TDLProcess.Run('cmd.exe', ['/c', Bat], pWork, pTimeoutMs).ExitCode;
end;

class function T5S5.MarkerLine(const pText, pMarker: string): Integer;
begin
  var Ls: TArray<string>:= pText.Replace(#13#10, #10).Split([#10]);
  for var I: Integer:= 0 to High(Ls) do
    if TRegEx.IsMatch(Ls[I], '// ' + TRegEx.Escape(pMarker) + '$') then
      Exit(I + 1);
  Result:= -1;
end;

class function T5S5.BlockAbove(const pPath, pDeclRx: string): string;
begin
  Result:= '';
  var Ls: TArray<string>:= TFile.ReadAllLines(pPath);
  for var I: Integer:= 0 to High(Ls) do
    if TRegEx.IsMatch(Ls[I], pDeclRx) then
    begin
      var K: Integer:= I - 1;
      while (K >= 0) and Ls[K].TrimLeft.StartsWith('///') do
      begin
        Result:= Ls[K] + (if Result = '' then '' else #10 + Result);
        Dec(K);
      end;
      Exit;
    end;
end;

end.
