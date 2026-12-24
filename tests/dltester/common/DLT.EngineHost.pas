unit DLT.EngineHost;

/// <summary>INPROC-HOST (1.69): one call for a twin that needs the engine -- a spawned drag-lint.exe
/// (TDLProcess.Run) by DEFAULT; in-process (TDLEngine.Run, route W) only when DLTESTER_HOST_ROUTE=inproc
/// AND the verb is in-process safe. Same TDLProcResult either way, so it is a
/// drop-in for `TDLProcess.Run(TDLPaths.EngineExe, ...)`.</summary>
/// <remarks>
/// <para>Why: 1.68.3 found the slow twins spawn-bound (3.4-3.6 s per bare `lint` spawn) because
/// their area helpers spawn every call; the in-process engine re-uses its compiled rule queries
/// and costs ~0.15 s per warm `lint`.</para>
/// <para>In-process safe = an ALLOWLIST of verbs (lint, lint-all, index, query, sql, rules, ...):
/// a verb that Halts, reads stdin, talks to the control channel, or was simply never reviewed
/// spawns. An argument with a double quote spawns too (ParamStr cannot carry it in-process).</para>
/// <para>Route (decision 2026-12-11, 1.69 full-run A/B): SPAWN is the default, because the in-process full run was slower and its t4e10 shard hit the 240 min cap. DLTESTER_HOST_ROUTE=inproc opts in; spawn or unset both mean spawn (spawn kept as a no-op).
/// DLTESTER_ENGINE_MODE=exe still spawns through TDLEngine.Run's own exe mode.</para>
/// <para>In-process the timeout is not enforced (a call cannot be killed); a twin that tests a hang
/// must spawn. Engine home in-process = the tester's own folder (staged by DLBattery.exe build), not
/// the folder of TDLPaths.EngineExe. Thread-safety: as TDLEngine -- one in-process Run at a time.</para>
/// </remarks>

interface

uses
  DLT.Process;

type
  /// <summary>Engine call router for twins: spawn by default, in-process when opted in and safe.</summary>
  TDLEngineHost = class
  public
    /// <summary>Whether pArgs can run in this process.</summary>
    /// <param name="pArgs">The engine arguments; pArgs[0] is the verb.</param>
    /// <returns>True when the verb is on the allowlist and no argument holds a double quote.</returns>
    class function IsInProcSafe(const pArgs: array of string): Boolean;
    /// <summary>Runs `drag-lint &lt;pArgs...&gt;` in pWorkDir, in-process only when IsInProcSafe and
    /// DLTESTER_HOST_ROUTE=inproc, else as a spawned engine (the default).</summary>
    /// <param name="pArgs">The engine arguments.</param>
    /// <param name="pWorkDir">The working directory of the call; '' keeps the current one.</param>
    /// <param name="pTimeoutMs">Hard limit of the spawn route only.</param>
    /// <returns>Exit code, stdout, stderr, wall time. In-process, an exception that escaped the
    /// CLI's Run gives ExitCode -1 and its text appended to StdErr.</returns>
    /// <exception cref="EFileNotFoundException">Spawn route without an engine exe (DLTESTER_ENGINE_EXE unset, no tree build).</exception>
    class function Go(const pArgs: array of string; const pWorkDir: string;
      pTimeoutMs: Cardinal = DLT_DEFAULT_TIMEOUT_MS): TDLProcResult; overload;
    /// <summary>As Go, for an explicit engine exe (a hermetic copy, a staged engine).</summary>
    /// <param name="pExe">Engine exe to spawn; in-process its folder becomes the engine home
    /// (TDLEngine.SetEngineHome), so drag-lint.json and rules\ come from pExe's folder in BOTH routes.
    /// '' means TDLPaths.EngineExe.</param>
    /// <param name="pArgs">The engine arguments.</param>
    /// <param name="pWorkDir">Working directory of the call.</param>
    /// <param name="pTimeoutMs">Hard limit of the spawn route only.</param>
    /// <returns>As Go.</returns>
    /// <exception cref="EFileNotFoundException">As Go.</exception>
    class function Go(const pExe: string; const pArgs: array of string; const pWorkDir: string;
      pTimeoutMs: Cardinal = DLT_DEFAULT_TIMEOUT_MS): TDLProcResult; overload;
  end;

implementation

uses
  System.SysUtils,
  DLT.Engine,
  DLT.Paths;

const
  /// <summary>Verbs reviewed as in-process safe: no Halt, no stdin, no control channel; their
  /// per-run state is dropped by DRagLint.CLI.Run's finally (1.66 INPROC).</summary>
  INPROC_VERBS: array[0..13] of string = ('lint', 'lint-all', 'index', 'query', 'sql', 'rules',
    'outline', 'context', 'find-unit', 'resolve-dbs', 'info', 'schema', 'usages', 'impact');
  ROUTE_VAR = 'DLTESTER_HOST_ROUTE';
  ROUTE_INPROC = 'inproc';

class function TDLEngineHost.IsInProcSafe(const pArgs: array of string): Boolean;
begin
  if Length(pArgs) = 0 then Exit(False);
  for var A: string in pArgs do
    if (A = '') or A.Contains('"') then Exit(False);
  Result:= False;
  for var V: string in INPROC_VERBS do
    if SameText(pArgs[0], V) then Exit(True);
end;

class function TDLEngineHost.Go(const pArgs: array of string; const pWorkDir: string;
  pTimeoutMs: Cardinal): TDLProcResult;
begin
  Result:= Go('', pArgs, pWorkDir, pTimeoutMs);
end;

class function TDLEngineHost.Go(const pExe: string; const pArgs: array of string; const pWorkDir: string;
  pTimeoutMs: Cardinal): TDLProcResult;
begin
  Result:= Default(TDLProcResult);
  var Exe: string:= pExe;
  if Exe = '' then Exe:= TDLPaths.EngineExe;
  if Exe = '' then
    raise EFileNotFoundException.Create('DLT.EngineHost: no engine exe (set DLTESTER_ENGINE_EXE or build src\cli)');
  if IsInProcSafe(pArgs) and SameText(GetEnvironmentVariable(ROUTE_VAR).Trim, ROUTE_INPROC)
    and (TDLEngine.Mode = emInProc) then
  begin
    TDLEngine.SetEngineHome(Exe);
    try
      var R: TDLRunResult:= TDLEngine.Run(pArgs, pWorkDir);
      Result.ExitCode:= R.ExitCode;
      Result.StdOut:= R.StdOut;
      Result.StdErr:= R.StdErr + (if R.Escaped <> '' then 'DLT.EngineHost: escaped the CLI''s Run: ' + R.Escaped + sLineBreak else '');
      Result.ElapsedMs:= R.ElapsedMs;
    finally
      TDLEngine.SetEngineHome('');
    end;
    Exit;
  end;
  Result:= TDLProcess.Run(Exe, pArgs, pWorkDir, pTimeoutMs);
end;

end.