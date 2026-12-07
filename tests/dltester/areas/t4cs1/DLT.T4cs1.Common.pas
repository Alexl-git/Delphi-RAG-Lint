unit DLT.T4cs1.Common;

/// <summary>Shared helpers of the t4cs1 twins (DTEST4C slice 1, 1.69): the battery-driver guards (run_battery_*_guard.ps1, run_busy_beat style) run tests\run_battery.ps1 or a lib\*.ps1 helper in a pwsh child; this unit holds the pwsh spawn, the case-insensitive match the runners get from -match, and the hermetic arena (a COPY of the real driver plus one sleeping runner).</summary>
/// <remarks>Scratch folders come from TC4Fx (run root, hygiene rule); nothing here runs dcc or msbuild.</remarks>

interface

uses
  System.SysUtils,
  DLT.Process,
  DLT.T2c4.Common;

const
  /// <summary>Default hard limit of one pwsh child: 3 minutes.</summary>
  CHILD_TIMEOUT_MS = 180000;

type
  /// <summary>Static helpers shared by the t4cs1 twins.</summary>
  TT4cs1 = class
  public
    /// <summary>PowerShell -match: a case-insensitive regex search.</summary>
    /// <param name="pText">Subject.</param>
    /// <param name="pPattern">Pattern (inline (?m) / (?s) allowed).</param>
    /// <returns>True when the pattern is found.</returns>
    class function Rx(const pText, pPattern: string): Boolean;
    /// <summary>Runs pwsh.exe -NoProfile with the given arguments.</summary>
    /// <param name="pFx">The scratch fixture (its folder is the child's cwd unless pCwd is given).</param>
    /// <param name="pArgs">Arguments after -NoProfile.</param>
    /// <param name="pCwd">Child's working directory, '' = the scratch folder.</param>
    /// <param name="pTimeoutMs">Hard limit.</param>
    /// <returns>Exit code and captured output.</returns>
    class function Pwsh(pFx: TC4Fx; const pArgs: array of string; const pCwd: string = '';  // dl:ok default-parameter@8c65 -- REVIEWED 2026-12-06 DTEST4C: static helper API of the t4cs1 twins; every caller wants the same default cwd / time limit, an overload per default would add two routines for no caller
      pTimeoutMs: Cardinal = CHILD_TIMEOUT_MS): TDLProcResult;  // dl:ok default-parameter@84aa -- REVIEWED 2026-12-06 DTEST4C: static helper API of the t4cs1 twins; every caller wants the same default cwd / time limit, an overload per default would add two routines for no caller
    /// <summary>Reads a file of the repository tree.</summary>
    /// <param name="pRel">Path relative to the repository root.</param>
    /// <returns>The text.</returns>
    class function RepoText(const pRel: string): string;
    /// <summary>A private copy of the lane engine (exe, DLLs, castlib, rules) in a scratch sub folder, so a twin can put its own drag-lint.json beside it.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pSub">Sub folder under the scratch folder.</param>
    /// <returns>Full path of the copied drag-lint.exe.</returns>
    class function EngineCopy(pFx: TC4Fx; const pSub: string): string;
    /// <summary>Builds the hermetic arena of the driver guards: tests\run_battery.ps1 copied from the tree, plus tests\sleepy\&lt;name&gt;.ps1 sleeping 30 s.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pSleeper">Runner name (no extension).</param>
    /// <param name="pSub">Folder under the scratch folder that becomes the arena.</param>
    /// <returns>The arena root.</returns>
    class function Arena(pFx: TC4Fx; const pSleeper, pSub: string): string;
    /// <summary>Drives the arena copy of run_battery.ps1 (-SkipPrepare, -LogDir under the scratch folder).</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pArena">Arena root from Arena.</param>
    /// <param name="pTag">Log folder tag.</param>
    /// <param name="pExtra">Driver arguments (-Include, -TimeoutSec ...).</param>
    /// <returns>Exit code and captured output (stdout only is what the runners read).</returns>
    class function Battery(pFx: TC4Fx; const pArena, pTag: string; const pExtra: array of string): TDLProcResult;
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths;

class function TT4cs1.Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

class function TT4cs1.Pwsh(pFx: TC4Fx; const pArgs: array of string; const pCwd: string; pTimeoutMs: Cardinal): TDLProcResult;
begin
  var A: TArray<string>:= ['-NoProfile'];
  for var S: string in pArgs do
    A:= A + [S];
  Result:= TDLProcess.Run('pwsh.exe', A, (if pCwd = '' then pFx.Work else pCwd), pTimeoutMs);
end;

class function TT4cs1.RepoText(const pRel: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo(pRel));
end;

class function TT4cs1.EngineCopy(pFx: TC4Fx; const pSub: string): string;
begin
  var Dir: string:= ExcludeTrailingPathDelimiter(ExtractFileDir(TDLPaths.EngineExe));
  var Dest: string:= pFx.P(pSub);
  TDirectory.CreateDirectory(Dest);
  for var F: string in TDirectory.GetFiles(Dir) do
  begin
    var N: string:= ExtractFileName(F);
    if SameText(N, 'drag-lint.exe') or SameText(ExtractFileExt(N), '.dll') or SameText(ExtractFileExt(N), '.castlib') then
      TFile.Copy(F, Dest + '\' + N, True);
  end;
  if TDirectory.Exists(Dir + '\rules') then
    for var F: string in TDirectory.GetFiles(Dir + '\rules', '*', TSearchOption.soAllDirectories) do
    begin
      var Dst: string:= Dest + '\rules\' + F.Substring(Length(Dir + '\rules\'));
      TDirectory.CreateDirectory(ExtractFileDir(Dst));
      TFile.Copy(F, Dst, True);
    end;
  Result:= Dest + '\drag-lint.exe';
end;

class function TT4cs1.Arena(pFx: TC4Fx; const pSleeper, pSub: string): string;
begin
  Result:= pFx.P(pSub);
  TDirectory.CreateDirectory(Result + '\tests\sleepy');
  TFile.Copy(TDLPaths.Repo('tests\run_battery.ps1'), Result + '\tests\run_battery.ps1', True);
  TFile.WriteAllText(Result + '\tests\sleepy\' + pSleeper + '.ps1', 'Start-Sleep -Seconds 30' + #13#10, TEncoding.ASCII);
end;

class function TT4cs1.Battery(pFx: TC4Fx; const pArena, pTag: string; const pExtra: array of string): TDLProcResult;
begin
  var A: TArray<string>:= ['-NonInteractive', '-File', pArena + '\tests\run_battery.ps1', '-SkipPrepare'];
  for var S: string in pExtra do
    A:= A + [S];
  A:= A + ['-LogDir', pFx.P('logs_' + pTag)];
  Result:= Pwsh(pFx, A, pArena);
end;

end.
