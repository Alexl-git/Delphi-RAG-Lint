unit DLT.V1683Pipe.Common;

/// <summary>Shared helpers of the v1683pipe twins (1.68.3 lane PIPE): a spawned engine run with stdout and
/// stderr apart and optional environment variables, and the case-insensitive match PowerShell's -match does.</summary>
/// <remarks>Every engine call is a SPAWNED process (DLTESTER_ENGINE_EXE, via DLT.Process). Environment variables
/// are set in this process around the spawn and removed afterwards. Category v1683pipe.</remarks>

interface

const
  /// <summary>The runners' own kill limit for one engine run (120 s).</summary>
  DEFAULT_TIMEOUT_MS = 120000;

type
  /// <summary>One spawned engine run.</summary>
  TPipeRes = record
    /// <summary>Exit code of the engine.</summary>
    Code: Integer;
    /// <summary>stdout.</summary>
    Out: string;
    /// <summary>stderr.</summary>
    Err: string;
    /// <summary>Wall-clock milliseconds of the run.</summary>
    Ms: Int64;
    /// <summary>stdout followed by stderr (the runners' 2>&1 capture).</summary>
    function Both: string;
  end;

  /// <summary>Static helpers of the v1683pipe area.</summary>
  TPipe = class
  public
    /// <summary>Runs the lane engine with a working directory and environment variables.</summary>
    /// <param name="pCwd">Working directory.</param>
    /// <param name="pArgs">Engine arguments (none may hold a double quote).</param>
    /// <param name="pEnv">NAME=VALUE pairs set for the child only; empty for none.</param>
    /// <param name="pTimeoutMs">Hard limit; the tree is killed at expiry.</param>
    /// <returns>Exit code, stdout, stderr, elapsed milliseconds.</returns>
    class function Go(const pCwd: string; const pArgs: array of string; const pEnv: array of string; pTimeoutMs: Cardinal = DEFAULT_TIMEOUT_MS): TPipeRes;
    /// <summary>PowerShell's -match: a case-insensitive regular expression search.</summary>
    /// <param name="pText">The text.</param>
    /// <param name="pPattern">The pattern.</param>
    /// <returns>True when the pattern matches somewhere in the text.</returns>
    class function M(const pText, pPattern: string): Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  System.Diagnostics,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s1.Common;

function TPipeRes.Both: string;
begin
  Result:= Out + Err;
end;

class function TPipe.Go(const pCwd: string; const pArgs: array of string; const pEnv: array of string; pTimeoutMs: Cardinal): TPipeRes;
begin
  for var E: string in pEnv do
    SetEnvironmentVariable(PChar(E.Substring(0, E.IndexOf('='))), PChar(E.Substring(E.IndexOf('=') + 1)));
  var Sw: TStopwatch:= TStopwatch.StartNew;
  try
    var R: TDLProcResult:= TDLProcess.Run(TT3.Exe, pArgs, pCwd, pTimeoutMs);
    Result.Code:= R.ExitCode;
    Result.Out:= R.StdOut;
    Result.Err:= R.StdErr;
  finally
    Result.Ms:= Sw.ElapsedMilliseconds;
    for var E: string in pEnv do
      SetEnvironmentVariable(PChar(E.Substring(0, E.IndexOf('='))), nil);
  end;
end;

class function TPipe.M(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

end.