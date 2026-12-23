unit DLT.T170ag.Ps02Common;

/// <summary>Shared helpers of the four PS24-02 twins (run_cyclefix_b1_memberwrite_dcc, _b4d_dcc, _ctorinv_dcc, _ctorwide_dcc): the
/// library DB the plans read, a plan / apply / cycles run with extra engine arguments, the oversize-file count and the planned-sites list.</summary>
/// <remarks>The platform library DB is only passed as --library-db (read only; the runners that copied it did so to be immune to a concurrent
/// re-index, the twins read it in place like DLT.T170ag.MemberRun). Every engine apply goes through the machine-wide dcc gate. Not thread-safe.</remarks>

interface

uses
  DLT.T4e6.Common;

type
  /// <summary>Static helpers.</summary>
  TPs02 = class
  public
    /// <summary>The --library-db of the plans: DLTESTER_AG_LIBRARY_DB (a COPY, for lanes that must not open the real one) or the platform library.</summary>
    /// <returns>The path.</returns>
    class function LibDb: string;
    /// <summary>Indexes a project into the fixture and runs `cycles --plan` with extra arguments (the runners' Get-Plan / Invoke-Cycles).</summary>
    /// <param name="pFx">Scratch fixture.</param>
    /// <param name="pDproj">Project.</param>
    /// <param name="pTag">DB tag.</param>
    /// <param name="pLib">--library-db value ('none' allowed).</param>
    /// <param name="pExtra">Extra arguments (for example --ctor-wide).</param>
    /// <param name="pCode">Engine exit code.</param>
    /// <returns>The stdout text.</returns>
    class function PlanOf(pFx: TT4e6Fx; const pDproj, pTag, pLib: string; const pExtra: array of string; out pCode: Integer): string;
    /// <summary>Indexes a project and runs `cycles` (no --plan) with --library-db, stdout only (the runners' Invoke-Cycles with no extra).</summary>
    /// <param name="pFx">Scratch fixture.</param>
    /// <param name="pDproj">Project.</param>
    /// <param name="pTag">DB tag.</param>
    /// <param name="pLib">--library-db value.</param>
    /// <returns>The stdout text.</returns>
    class function CyclesOf(pFx: TT4e6Fx; const pDproj, pTag, pLib: string): string;
    /// <summary>Indexes a project and runs `cycles --fix --apply` with the given middle arguments through the dcc gate.</summary>
    /// <param name="pFx">Scratch fixture.</param>
    /// <param name="pDproj">Project.</param>
    /// <param name="pTag">DB tag.</param>
    /// <param name="pMid">Arguments between --apply and --project (flags, --cycle, --build-timeout).</param>
    /// <param name="pExit">Engine exit code.</param>
    /// <param name="pOut">stdout + stderr.</param>
    class procedure ApplyOf(pFx: TT4e6Fx; const pDproj, pTag: string; const pMid: array of string; out pExit: Integer; out pOut: string);
    /// <summary>Count of files over pMB megabytes under a folder (a library copy is about 3500 MB; the fixture trees are KBs).</summary>
    /// <param name="pDir">Folder.</param>
    /// <param name="pMB">Threshold in megabytes.</param>
    /// <returns>The count.</returns>
    class function BigFiles(const pDir: string; pMB: Double): Integer;
    /// <summary>The classes of a plan's `**Constructor inversion:** `TX.` lines, unique, sorted, joined with a comma.</summary>
    /// <param name="pPlan">Plan text.</param>
    /// <returns>The joined class names.</returns>
    class function Sites(const pPlan: string): string;
    /// <summary>True when no drag-lint.json lies beside the engine exe the twins run (the runners' H1 hermetic check).</summary>
    /// <returns>True when hermetic.</returns>
    class function Hermetic: Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T2c4.Common,
  DLT.T170ag.Common;  // dl:unit DLT.T170ag.Common accepted

class function TPs02.LibDb: string;
begin
  Result:= GetEnvironmentVariable('DLTESTER_AG_LIBRARY_DB');
  if Result = '' then
    Result:= AG_LIBRARY_WIN64;
end;

class function TPs02.PlanOf(pFx: TT4e6Fx; const pDproj, pTag, pLib: string; const pExtra: array of string; out pCode: Integer): string;
begin
  var Db: string:= pFx.P(pTag + '.sqlite');
  pFx.IndexProject(pDproj, Db);
  pFx.OutOnly:= True;
  var Args: TArray<string>:= ['cycles', '--db', Db, '--plan', '--library-db', pLib];
  for var A: string in pExtra do
    Args:= Args + [A];
  var R: TC4Res:= pFx.Run(Args);
  pCode:= R.Code;
  Result:= R.Out;
end;

class function TPs02.CyclesOf(pFx: TT4e6Fx; const pDproj, pTag, pLib: string): string;
begin
  var Db: string:= pFx.P(pTag + '.sqlite');
  pFx.IndexProject(pDproj, Db);
  pFx.OutOnly:= True;
  Result:= pFx.Run(['cycles', '--db', Db, '--library-db', pLib]).Out;
end;

class procedure TPs02.ApplyOf(pFx: TT4e6Fx; const pDproj, pTag: string; const pMid: array of string; out pExit: Integer; out pOut: string);
begin
  var Db: string:= pFx.P(pTag + '.sqlite');
  pFx.IndexProject(pDproj, Db);
  var Args: TArray<string>:= ['cycles', '--fix', '--apply'];
  for var A: string in pMid do
    Args:= Args + [A];
  Args:= Args + ['--project', pDproj, '--db', Db, '--library-db', LibDb];
  var R: TDLProcResult:= TT4eDcc.GatedRun(TDLPaths.EngineExe, Args, pFx.Work);
  pExit:= R.ExitCode;
  pOut:= R.StdOut + R.StdErr;
end;

class function TPs02.BigFiles(const pDir: string; pMB: Double): Integer;
begin
  Result:= 0;
  for var F: string in TDirectory.GetFiles(pDir, '*', TSearchOption.soAllDirectories) do
    if TFile.GetSize(F) > pMB * 1024 * 1024 then
      Inc(Result);
end;

class function TPs02.Sites(const pPlan: string): string;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    for var M: TMatch in TRegEx.Matches(pPlan, '\*\*Constructor inversion:\*\* `(\w+)\.') do
      if not L.Contains(M.Groups[1].Value) then
        L.Add(M.Groups[1].Value);
    L.Sort;
    Result:= string.Join(',', L.ToArray);
  finally
    L.Free;
  end;
end;

class function TPs02.Hermetic: Boolean;
begin
  Result:= not TFile.Exists(TPath.Combine(TPath.GetDirectoryName(TDLPaths.EngineExe), 'drag-lint.json'));
end;

end.
