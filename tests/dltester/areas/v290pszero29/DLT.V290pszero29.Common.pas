unit DLT.V290pszero29.Common;

/// <summary>Shared helper of the v290pszero29 twins: asks a PowerShell PRODUCT script a list of questions in one pwsh child
/// and gives back one typed answer per question, so every verdict is taken in Delphi.</summary>
/// <remarks>The subjects of these twins are functions of product scripts (build\, tools\, charts\src\); PowerShell runs them,
/// nothing else. The unit names no shell: the caller passes it, and its own unit has the row in parity\PWSH-ALLOW.tsv.
/// Stateless; not thread-safe because the scratch folder belongs to the caller.</remarks>

interface

type
  /// <summary>What one question returned.</summary>
  TPsAnswer = record
    /// <summary>The output objects as text, in order.</summary>
    Values: TArray<string>;
    /// <summary>The message of the exception the question ended with; empty when it ended normally.</summary>
    Error: string;
    /// <summary>One value by position.</summary>
    /// <param name="pIndex">0-based position.</param>
    /// <returns>The text; empty when there is no such value.</returns>
    function Item(pIndex: Integer): string;
    /// <summary>Membership without regard to case (PowerShell -contains).</summary>
    /// <param name="pText">The value to look for.</param>
    /// <returns>True when present.</returns>
    function Has(const pText: string): Boolean;
    /// <summary>True when the question ended with an exception whose message matches (PowerShell try / catch with -match).</summary>
    /// <param name="pPattern">Regular expression, case ignored.</param>
    /// <returns>False as well when it ended normally.</returns>
    function Threw(const pPattern: string): Boolean;
    /// <summary>Values and error in one line, for a check's detail.</summary>
    /// <returns>The text.</returns>
    function Text: string;
  end;

  /// <summary>Runs questions against a dot-sourced script.</summary>
  TPsSubject = class
  public
    /// <summary>Dot-sources pLib in one pwsh child, runs every question in order and returns their answers.</summary>
    /// <param name="pShell">The PowerShell exe.</param>
    /// <param name="pWork">Existing scratch folder of the caller; two small files are written into it.</param>
    /// <param name="pLib">Script to dot-source first; empty = none.</param>
    /// <param name="pCalls">The questions: one line of PowerShell each, 7-bit ASCII.</param>
    /// <returns>As many answers as questions. A question the child never came to has the child's output as its Error.</returns>
    /// <exception cref="EOSError">The shell could not be started.</exception>
    class function Ask(const pShell, pWork, pLib: string; const pCalls: TArray<string>): TArray<TPsAnswer>;
    /// <summary>A PowerShell single-quoted literal.</summary>
    /// <param name="pText">The text.</param>
    /// <returns>The quoted text.</returns>
    class function Quote(const pText: string): string;
    /// <summary>PowerShell -match: a regular expression, case ignored.</summary>
    /// <param name="pText">Subject.</param>
    /// <param name="pPattern">Pattern.</param>
    /// <returns>True when it occurs.</returns>
    class function Match(const pText, pPattern: string): Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.WorkDir;

const
  ANSWER = 'ANSWER ';
  ASK_PS1 = '''
    param([string]$Lib, [string]$Calls)
    $ErrorActionPreference = 'Stop'
    if ($Lib) { . $Lib }
    foreach ($c in [IO.File]::ReadAllLines($Calls)) {
      $v = @(); $e = ''
      try { $v = @(& ([scriptblock]::Create($c)) | ForEach-Object { "$_" }) } catch { $e = "$_"; if (-not $e) { $e = 'an exception without a message' } }
      'ANSWER ' + (ConvertTo-Json -Compress -InputObject @{ v = $v; e = $e })
    }
    ''';

function TPsAnswer.Item(pIndex: Integer): string;
begin
  Result:= if pIndex < Length(Values) then Values[pIndex] else '';
end;

function TPsAnswer.Has(const pText: string): Boolean;
begin
  Result:= False;
  for var V: string in Values do
    if SameText(V, pText) then
      Exit(True);
end;

function TPsAnswer.Threw(const pPattern: string): Boolean;
begin
  Result:= (Error <> '') and TPsSubject.Match(Error, pPattern);
end;

function TPsAnswer.Text: string;
begin
  Result:= '[' + string.Join(',', Values) + ']' + (if Error = '' then '' else ' error: ' + Error);
end;

class function TPsSubject.Quote(const pText: string): string;
begin
  Result:= '''' + pText.Replace('''', '''''') + '''';
end;

class function TPsSubject.Match(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

function ParseAnswer(const pJson: string): TPsAnswer;
begin
  Result:= Default(TPsAnswer);
  var J: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    if J = nil then
    begin
      Result.Error:= 'not JSON: ' + pJson;
      Exit;
    end;
    Result.Error:= J.GetValue<string>('e');
    for var V: TJSONValue in J.GetValue<TJSONArray>('v') do
      Result.Values:= Result.Values + [V.Value];
  finally
    J.Free;
  end;
end;

class function TPsSubject.Ask(const pShell, pWork, pLib: string; const pCalls: TArray<string>): TArray<TPsAnswer>;
begin
  Result:= nil;
  var Tag: string:= TDLWorkDir.UniqueTag;
  var Script: string:= TPath.Combine(pWork, 'ask-' + Tag + '.ps1');
  var Calls: string:= TPath.Combine(pWork, 'ask-' + Tag + '.txt');
  TDLWorkDir.WriteAsciiCrlf(Script, ASK_PS1);
  TDLWorkDir.WriteAsciiCrlf(Calls, string.Join(#13#10, pCalls));
  var R: TDLProcResult:= TDLProcess.Run(pShell, ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', Script, '-Lib', pLib, '-Calls', Calls], pWork);
  for var Line: string in R.StdOut.Replace(#13, '').Split([#10]) do
    if Line.StartsWith(ANSWER) then
      Result:= Result + [ParseAnswer(Line.Substring(Length(ANSWER)))];
  while Length(Result) < Length(pCalls) do
  begin
    var Missing: TPsAnswer:= Default(TPsAnswer);
    Missing.Error:= 'no answer, exit ' + IntToStr(R.ExitCode) + ': ' + R.Both.Trim;
    Result:= Result + [Missing];
  end;
end;

end.
