unit DLT.T2a3.Util;

/// <summary>Shared helpers of the "t2a3" twins (DTEST2a helper 3): fixture writing from line arrays and a
/// one-call verb runner that returns stdout and exit code.</summary>
/// <remarks>Every engine call runs in-process through TDLEngine; one Run at a time.</remarks>

interface

uses
  System.RegularExpressions;

type
  /// <summary>Static helpers for the t2a3 twins.</summary>
  TT2a3 = class
  public
    /// <summary>Case-insensitive regex match, as PowerShell -match does.</summary>
    /// <param name="pText">Text to search.</param>
    /// <param name="pPattern">Regex pattern.</param>
    /// <param name="pExtra">Extra options (e.g. roMultiLine).</param>
    /// <returns>True when the pattern matches.</returns>
    class function Rx(const pText, pPattern: string; pExtra: TRegExOptions = []): Boolean;
    /// <summary>Counts the lines of a text that match a pattern (case-insensitive).</summary>
    /// <param name="pText">Text, split on LF.</param>
    /// <param name="pPattern">Regex pattern.</param>
    /// <returns>The number of matching lines.</returns>
    class function CountLines(const pText, pPattern: string): Integer;
    /// <summary>Writes a fixture file as 7-bit ASCII with CRLF line ends, creating its folder.</summary>
    /// <param name="pPath">Target file.</param>
    /// <param name="pLines">The lines (no terminators).</param>
    class procedure Put(const pPath: string; const pLines: array of string);
    /// <summary>Runs one verb in-process and returns its stdout.</summary>
    /// <param name="pArgs">Arguments after the exe name.</param>
    /// <param name="pWork">Working directory for the call.</param>
    /// <param name="pCode">Out: the exit code.</param>
    /// <returns>The stdout text.</returns>
    class function Verb(const pArgs: array of string; const pWork: string; out pCode: Integer): string;
    /// <summary>Runs one verb in-process and returns stdout and stderr joined.</summary>
    /// <param name="pArgs">Arguments after the exe name.</param>
    /// <param name="pWork">Working directory for the call.</param>
    /// <param name="pCode">Out: the exit code.</param>
    /// <returns>Stdout followed by stderr.</returns>
    class function Both(const pArgs: array of string; const pWork: string; out pCode: Integer): string;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.WorkDir;

class function TT2a3.Rx(const pText, pPattern: string; pExtra: TRegExOptions): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase] + pExtra);
end;

class function TT2a3.CountLines(const pText, pPattern: string): Integer;
begin
  Result:= 0;
  for var L: string in pText.Split([#10]) do
    if Rx(L, pPattern) then
      Inc(Result);
end;

class procedure TT2a3.Put(const pPath: string; const pLines: array of string);
begin
  TDirectory.CreateDirectory(TPath.GetDirectoryName(pPath));
  TDLWorkDir.WriteAsciiCrlf(pPath, string.Join(#10, pLines) + #10);
end;

class function TT2a3.Verb(const pArgs: array of string; const pWork: string; out pCode: Integer): string;
begin
  var R: TDLRunResult:= TDLEngine.Run(pArgs, pWork);
  pCode:= R.ExitCode;
  Result:= R.StdOut;
end;

class function TT2a3.Both(const pArgs: array of string; const pWork: string; out pCode: Integer): string;
begin
  var R: TDLRunResult:= TDLEngine.Run(pArgs, pWork);
  pCode:= R.ExitCode;
  Result:= R.StdOut + R.StdErr;
end;

end.
