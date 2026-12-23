unit DLT.Ps2408.Common;

/// <summary>Shared build-and-run step of the ps2408 twins (the tests\plugin runners): a harness .dpr under tests\ built with the gated dcc64 into a scratch folder and run, its output read as check lines.</summary>
/// <remarks>Mirrors the build half of run_codelens_cache_lru.ps1 / run_cli_async.ps1 / run_convert_request_writer.ps1 (dcc64 -B, BUILD_EXITCODE=0 and no "Error:" in the log). The source root is TPs2408.Root, so DL_PS2408_ROOT swaps in a mutated mirror for the RED runs. The scratch folder is a TT4e7Fx folder, dropped when the fixture ends.</remarks>

interface

uses
  DLT.Process,
  DLT.T2c4.Common,
  DLT.T4e7.Common;

type
  /// <summary>Build-and-run helpers of the ps2408 twins.</summary>
  TPs2408 = class
  public
    /// <summary>The source root of the harness and its units: DL_PS2408_ROOT when set (a mutated mirror for the RED runs), else the repository root.</summary>
    /// <param name="pRelative">Path below the root.</param>
    /// <returns>The absolute path.</returns>
    class function Root(const pRelative: string): string;
    /// <summary>The -B switch plus an optional -U search path of folders below the repository root.</summary>
    /// <param name="pFolders">Folders relative to the root (e.g. 'src\core'); empty = no -U.</param>
    /// <returns>The switch text for HarnessBuild.</returns>
    class function Switches(const pFolders: array of string): string;
    /// <summary>Builds tests\pDpr into pFx's 'out' folder and records the build check.</summary>
    /// <param name="pRec">Recorder; the caller owns it.</param>
    /// <param name="pFx">Scratch fixture; the caller owns it and keeps it until the runs are over.</param>
    /// <param name="pBuildId">Id of the build check.</param>
    /// <param name="pDpr">Harness file name under tests\.</param>
    /// <param name="pSwitches">Switches from Switches().</param>
    /// <param name="pExe">The harness exe when the build passed.</param>
    /// <returns>Whether the build passed and the exe exists.</returns>
    class function Build(pRec: TC4Rec; pFx: TT4e7Fx; const pBuildId, pDpr, pSwitches: string; out pExe: string): Boolean;
    /// <summary>Runs a harness exe in its scratch folder with the plugin log folder pointed into it (the runner's H06 line).</summary>
    /// <param name="pExe">Harness exe.</param>
    /// <param name="pArgs">Arguments (mode word).</param>
    /// <returns>The run result.</returns>
    class function RunExe(const pExe: string; const pArgs: array of string): TDLProcResult;
    /// <summary>Whether the text holds a "N passed, 0 failed" summary line.</summary>
    /// <param name="pText">Harness output.</param>
    /// <returns>True when the summary is there with zero failures.</returns>
    class function SummaryOk(const pText: string): Boolean;
    /// <summary>Builds a harness that prints one marked line per passing check, runs it and records build, every name and the exit check.</summary>
    /// <param name="pRec">Recorder; the caller owns it.</param>
    /// <param name="pBuildId">Id of the build check.</param>
    /// <param name="pNames">Check names in the order the ids list them.</param>
    /// <param name="pExitId">Id of the exit-and-summary check.</param>
    /// <param name="pDpr">Harness file name under tests\.</param>
    /// <param name="pTag">Scratch folder tag.</param>
    /// <param name="pSwitches">Switches from Switches().</param>
    /// <param name="pMark">The line prefix of a passing check ('PASS  ' or '[PASS] ').</param>
    /// <returns>True when the build passed.</returns>
    /// <remarks>A failed build records every later id red ("not reached"), as the runner exits 2 there. A name passes when a line equals pMark + name (trailing blanks ignored), as the runner shows each failed check by the missing PASS line; the exit check carries the summary.</remarks>
    class function RunNamed(pRec: TC4Rec; const pBuildId: string; const pNames: array of string; const pExitId, pDpr, pTag, pSwitches, pMark: string): Boolean;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths;

const
  TAIL_LINES = 8;

{ Index of the first entry equal to pName (case-sensitive), -1 when none. }
function IndexText(const pName: string; const pList: TArray<string>): Integer;
begin
  for Result:= 0 to High(pList) do
    if pList[Result] = pName then
      Exit;
  Result:= -1;
end;

class function TPs2408.Root(const pRelative: string): string;
begin
  var Over: string:= GetEnvironmentVariable('DL_PS2408_ROOT');
  Result:= (if Over = '' then TDLPaths.Repo(pRelative) else TPath.Combine(Over, pRelative));
end;

class function TPs2408.Switches(const pFolders: array of string): string;
begin
  Result:= '-B';
  if Length(pFolders) = 0 then
    Exit;
  var Parts: TArray<string>:= [];
  for var F: string in pFolders do
    Parts:= Parts + [Root(F)];
  Result:= Result + ' -U"' + string.Join(';', Parts) + '"';
end;

class function TPs2408.Build(pRec: TC4Rec; pFx: TT4e7Fx; const pBuildId, pDpr, pSwitches: string; out pExe: string): Boolean;
begin
  var OutDir: string:= pFx.P('out');
  var B: TDLProcResult:= TT4e7.HarnessBuild(Root('tests'), pDpr, pSwitches, OutDir);
  pExe:= TPath.Combine(OutDir, TPath.GetFileNameWithoutExtension(pDpr) + '.exe');
  Result:= TT4e7.BuildOk(B) and TFile.Exists(pExe);
  pRec.Add(pBuildId, Result, TT4e7.Tail(B.StdOut, TAIL_LINES));
end;

class function TPs2408.RunExe(const pExe: string; const pArgs: array of string): TDLProcResult;
const
  LOG_ENV = 'DRAGLINT_PLUGIN_LOG_DIR';
begin
  var Dir: string:= TPath.GetDirectoryName(pExe);
  var Old: string:= GetEnvironmentVariable(LOG_ENV);
  SetEnvironmentVariable(PChar(LOG_ENV), PChar(TPath.Combine(Dir, 'plog')));
  try
    Result:= TDLProcess.Run(pExe, pArgs, Dir);
  finally
    SetEnvironmentVariable(PChar(LOG_ENV), (if Old = '' then nil else PChar(Old)));
  end;
end;

class function TPs2408.SummaryOk(const pText: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, '\d+ passed, 0 failed');
end;

class function TPs2408.RunNamed(pRec: TC4Rec; const pBuildId: string; const pNames: array of string; const pExitId, pDpr, pTag, pSwitches, pMark: string): Boolean;  // dl:ok too-many-parameters@43ee -- REVIEWED 2026-12-23 LINTSWEEP24: test helper: the parameters are the runner command-line fields one to one
begin
  var Fx: TT4e7Fx:= TT4e7Fx.Create(pTag);
  try
    var Exe: string;
    Result:= Build(pRec, Fx, pBuildId, pDpr, pSwitches, Exe);
    if not Result then
    begin
      for var N: string in pNames do
        pRec.Add(N, False, 'not reached: harness exe not built (the runner exits 2)');
      pRec.Add(pExitId, False, 'not reached: harness exe not built (the runner exits 2)');
      Exit;
    end;
    var R: TDLProcResult:= RunExe(Exe, []);
    var Summary: Boolean:= SummaryOk(R.Both);
    var Marked: TArray<string>:= [];
    for var L: string in TT4e7.Lines(R.Both) do
      if L.TrimLeft.StartsWith(pMark.TrimLeft) then
        Marked:= Marked + [L.TrimLeft.Substring(Length(pMark.TrimLeft)).TrimRight];
    for var N: string in pNames do
      pRec.Add(N, IndexText(N, Marked) >= 0, 'harness said: ' + TT4e7.Tail(R.Both, TAIL_LINES));
    pRec.Add(pExitId, (R.ExitCode = 0) and Summary, 'exit code ' + IntToStr(R.ExitCode) + '; ' + TT4e7.Tail(R.Both, 2));
  finally
    Fx.Free;
  end;
end;

end.
