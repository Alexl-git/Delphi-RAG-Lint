unit DLT.V260known26.Common;

/// <summary>KNOWN26 (2.6): what the area's fixtures share -- spawn the engine, write a small source, count raw control characters.</summary>

interface

uses
  DLT.Process;

const
  /// <summary>The line end of every generated source.</summary>
  CRLF = #13#10;
  /// <summary>The longest any one engine call of this area may take.</summary>
  ENGINE_TIMEOUT_MS = 180000;

/// <summary>Runs the engine under test.</summary>
/// <param name="pDir">Working directory.</param>
/// <param name="pArgs">The command line, one element per argument.</param>
/// <returns>Exit code and both streams.</returns>
function RunEngine(const pDir: string; const pArgs: TArray<string>): TDLProcResult;
/// <summary>Runs the engine and asserts its exit code.</summary>
/// <param name="pExit">The expected exit code.</param>
/// <param name="pDir">Working directory.</param>
/// <param name="pArgs">The command line, one element per argument.</param>
/// <returns>Exit code and both streams.</returns>
function EngineExits(pExit: Integer; const pDir: string; const pArgs: TArray<string>): TDLProcResult;
/// <summary>Writes an ASCII file, creating its folder.</summary>
/// <param name="pPath">Target path.</param>
/// <param name="pText">The content.</param>
procedure WriteSource(const pPath, pText: string);
/// <summary>A unit with one routine.</summary>
/// <param name="pUnit">The unit name.</param>
/// <param name="pBody">The routine's statements, each ended by CRLF.</param>
/// <param name="pRoutine">The routine's name.</param>
/// <returns>The unit's text.</returns>
function UnitText(const pUnit, pBody: string; const pRoutine: string = 'Go'): string;  // dl:ok default-parameter@282b -- REVIEWED 2026-12-24 SELFLZ26: test helper; most checks want the default

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DUnitX.TestFramework,
  DLT.Paths;

function RunEngine(const pDir: string; const pArgs: TArray<string>): TDLProcResult;
begin
  Result:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, pDir, ENGINE_TIMEOUT_MS);
end;

function EngineExits(pExit: Integer; const pDir: string; const pArgs: TArray<string>): TDLProcResult;
begin
  Result:= RunEngine(pDir, pArgs);
  Assert.AreEqual(pExit, Integer(Result.ExitCode), string.Join(' ', pArgs) + ': ' + Result.Both);
end;

procedure WriteSource(const pPath, pText: string);
begin
  TDirectory.CreateDirectory(TPath.GetDirectoryName(pPath));
  TFile.WriteAllText(pPath, pText, TEncoding.ASCII);
end;

function UnitText(const pUnit, pBody, pRoutine: string): string;
begin
  Result:= 'unit ' + pUnit + ';' + CRLF + CRLF + 'interface' + CRLF + CRLF + 'procedure ' + pRoutine + ';' + CRLF + CRLF +
    'implementation' + CRLF + CRLF + 'procedure ' + pRoutine + ';' + CRLF + 'begin' + CRLF + pBody + 'end;' + CRLF + CRLF + 'end.' + CRLF;
end;

end.