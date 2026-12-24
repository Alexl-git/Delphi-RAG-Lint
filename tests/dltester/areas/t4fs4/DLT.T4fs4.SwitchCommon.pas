unit DLT.T4fs4.SwitchCommon;

/// <summary>Shared helpers of the two drag-lint-switch twins (1.68 parity lane TB): where the staged drag-lint-switch.exe is and how to run it.</summary>
/// <remarks>drag-lint-switch.exe is a staged ARTIFACT (built by tests\battery.bat prepare --only switch, a Delphi compile), never built by a twin. Lookup order: the DLTESTER_SWITCH_EXE environment variable, the folder of the engine exe (DLTESTER_ENGINE_EXE), then src\tools\lsp-switch\Win64\Debug of the tree. A missing exe is a hard failure of the twin, never a pass. Category t4fs4.</remarks>

interface

uses
  DLT.Process;

type
  /// <summary>Locates and runs the staged drag-lint-switch.exe.</summary>
  TS4Switch = class
  public
    /// <summary>The staged switch exe.</summary>
    /// <returns>Absolute path of the exe.</returns>
    /// <exception cref="EFileNotFoundException">No staged exe found (the message names the three places looked at).</exception>
    class function Exe: string;
    /// <summary>Reports whether the switch exe is staged, without raising.</summary>
    /// <returns>Empty when staged; else the 'switch exe not staged at <path>' reason.</returns>
    class function Missing: string;
    /// <summary>Per-check guard: the FIRST caller of a process fails with the Missing text, every later caller is ignored (skipped), so a missing exe is ONE clear fail, not one fail per check.</summary>
    /// <remarks>No-op when the exe is staged.</remarks>
    class procedure RequireStaged;
    /// <summary>Runs the switch with its stdout and stderr merged, as the runners' `2&gt;&amp;1 | Out-String`.</summary>
    /// <param name="pArgs">The switch arguments.</param>
    /// <param name="pWorkDir">The child's current directory.</param>
    /// <returns>Exit code and captured output (use Both for the merged text).</returns>
    class function Run(const pArgs: array of string; const pWorkDir: string): TDLProcResult;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DUnitX.TestFramework,
  DLT.Paths;

var GReported: Boolean;

class function TS4Switch.Missing: string;
begin
  try
    Exe;
    Result:= '';
  except
    on E: EFileNotFoundException do Result:= E.Message;
  end;
end;

class procedure TS4Switch.RequireStaged;
begin
  var Why: string:= Missing;
  if Why = '' then Exit;
  if GReported then Assert.Pass('SKIP: ' + Why);
  GReported:= True;
  Assert.Fail(Why);
end;

class function TS4Switch.Exe: string;
begin
  Result:= GetEnvironmentVariable('DLTESTER_SWITCH_EXE');
  if (Result <> '') and TFile.Exists(Result) then Exit;
  var Beside: string:= TPath.Combine(ExtractFilePath(TDLPaths.EngineExe), 'drag-lint-switch.exe');
  if TFile.Exists(Beside) then Exit(Beside);
  var InTree: string:= TDLPaths.Repo('src\tools\lsp-switch\Win64\Debug\drag-lint-switch.exe');
  if TFile.Exists(InTree) then Exit(InTree);
  raise EFileNotFoundException.Create('switch exe not staged at ' + Beside + ': set DLTESTER_SWITCH_EXE, or put it beside the engine (' + Beside + '), or build ' + InTree);
end;

class function TS4Switch.Run(const pArgs: array of string; const pWorkDir: string): TDLProcResult;
begin
  Result:= TDLProcess.Run(Exe, pArgs, pWorkDir);
end;

end.
