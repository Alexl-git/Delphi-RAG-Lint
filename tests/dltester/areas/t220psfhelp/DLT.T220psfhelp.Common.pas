unit DLT.T220psfhelp.Common;

/// <summary>Shared helpers of the t220psfhelp twins (wave 2.2, lane PSFHELP): the twins of the runners that test a
/// PowerShell HELPER script spawn that helper through the shells below and check its output.</summary>
/// <remarks>Owner ruling 2026-12-21: for the runners listed in tests\dltester\parity\PWSH-SPAWN-ALLOWED.txt the Delphi twin MAY
/// spawn pwsh to run the helper; the helper stays PowerShell, only the PS test runner goes. This is the only unit of the area
/// that names a PowerShell exe; parity rule P5 accepts it only through that list. A missing shell is a failure unless the
/// runner itself skipped on it (the caller decides). Thread-safe: no state.</remarks>

interface

uses
  DLT.Process;

/// <summary>Full path of pwsh.exe found on PATH.</summary>
/// <returns>The path; '' when pwsh 7 is not installed.</returns>
function PsfPwshExe: string;

/// <summary>Full path of Windows PowerShell 5.1 (powershell.exe under SystemRoot).</summary>
/// <returns>The path; '' when it is not installed.</returns>
function PsfPs51Exe: string;

/// <summary>Runs a helper script file in a child shell, stdout and stderr captured together.</summary>
/// <param name="pShell">Full path of the shell (PsfPwshExe or PsfPs51Exe).</param>
/// <param name="pScript">Full path of the .ps1.</param>
/// <param name="pArgs">The script's own arguments.</param>
/// <param name="pWork">Working folder ('' = this process's).</param>
/// <returns>Exit code and output of the child.</returns>
/// <exception cref="EOSError">The shell could not be started.</exception>
function PsfRunScript(const pShell, pScript: string; const pArgs: array of string; const pWork: string = ''): TDLProcResult;

/// <summary>Runs one PowerShell command text in a pwsh child (the helper is dot-sourced inside it), stdout and stderr captured together.</summary>
/// <param name="pCommand">The command text for -Command.</param>
/// <param name="pWork">Working folder ('' = this process's).</param>
/// <returns>Exit code and output of the child.</returns>
/// <exception cref="EOSError">pwsh could not be started.</exception>
function PsfRunCommand(const pCommand: string; const pWork: string = ''): TDLProcResult;

/// <summary>Single-quotes a path for a PowerShell command text.</summary>
/// <param name="pPath">The path or text.</param>
/// <returns>The text as a PowerShell single-quoted literal.</returns>
function PsfQ(const pPath: string): string;

implementation

uses
  System.SysUtils,
  System.IOUtils;

function PsfPwshExe: string;
begin
  Result:= FileSearch('pwsh.exe', GetEnvironmentVariable('PATH'));
end;

function PsfPs51Exe: string;
begin
  Result:= TPath.Combine(GetEnvironmentVariable('SystemRoot'), 'System32\WindowsPowerShell\v1.0\powershell.exe');
  if not TFile.Exists(Result) then Result:= '';
end;

function PsfRunScript(const pShell, pScript: string; const pArgs: array of string; const pWork: string): TDLProcResult;
begin
  var A: TArray<string>:= ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', pScript];
  for var X: string in pArgs do
    A:= A + [X];
  Result:= TDLProcess.Run(pShell, A, pWork);
end;

function PsfRunCommand(const pCommand: string; const pWork: string): TDLProcResult;
begin
  Result:= TDLProcess.Run(PsfPwshExe, ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', pCommand], pWork);
end;

function PsfQ(const pPath: string): string;
begin
  Result:= '''' + pPath.Replace('''', '''''') + '''';
end;

end.
