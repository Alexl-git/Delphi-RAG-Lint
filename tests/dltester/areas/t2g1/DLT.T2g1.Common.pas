unit DLT.T2g1.Common;

/// <summary>Shared helpers of the t2g1 twins (DTEST2g, the run_migrate_* / run_naming_* / run_n* runners): JSON text escaping,
/// JSON reads of a written file, stdout-only engine runs and a PowerShell-style line search.</summary>
/// <remarks>Scratch folders come from TC4Fx (DLT.T2c4.Common, TDLWorkDir under the DLT.Temp run root). Every engine call runs
/// in-process through TDLEngine, one at a time.</remarks>

interface

uses
  System.SysUtils,
  System.JSON,
  DLT.Engine,
  DLT.T2c4.Common;

type
  /// <summary>Static helpers for the t2g1 twins.</summary>
  TT2g = class
  public
    /// <summary>Escapes a text for a JSON string literal (backslash and double quote).</summary>
    /// <param name="pText">The raw text, e.g. a Windows path.</param>
    /// <returns>The escaped text without the surrounding quotes.</returns>
    class function JEsc(const pText: string): string;
    /// <summary>Runs one engine verb and keeps stdout apart (the runner discarded stderr with 2&gt;$null).</summary>
    /// <param name="pFx">The scratch fixture (working directory).</param>
    /// <param name="pArgs">The verb and its arguments.</param>
    /// <returns>Exit code, stdout and stderr apart.</returns>
    class function Eng(pFx: TC4Fx; const pArgs: array of string): TDLRunResult;
    /// <summary>Parses a JSON file the engine wrote.</summary>
    /// <param name="pPath">File path.</param>
    /// <returns>The parsed value; nil when the file does not parse. The caller frees it.</returns>
    class function ReadJson(const pPath: string): TJSONValue;
    /// <summary>The section object of a manifest file by name.</summary>
    /// <param name="pRoot">The parsed manifest.</param>
    /// <param name="pName">Section name.</param>
    /// <returns>The section object (owned by pRoot); nil when absent.</returns>
    class function Section(pRoot: TJSONValue; const pName: string): TJSONObject;
    /// <summary>Tells whether the bytes start with a UTF-8 byte order mark.</summary>
    /// <param name="pBytes">The bytes.</param>
    /// <returns>True when EF BB BF leads.</returns>
    class function HasBom(const pBytes: TBytes): Boolean;
    /// <summary>Tells whether a byte array holds a line feed that no carriage return precedes.</summary>
    /// <param name="pBytes">The bytes.</param>
    /// <returns>True when a lone LF exists.</returns>
    class function HasLoneLf(const pBytes: TBytes): Boolean;
    /// <summary>The 1-based line number of the first line equal to a text (ordinal).</summary>
    /// <param name="pText">The file text.</param>
    /// <param name="pLine">The exact line.</param>
    /// <returns>The line number; 0 when no line equals it.</returns>
    class function LineOf(const pText, pLine: string): Integer;
    /// <summary>Case-sensitive regular-expression match (PowerShell -cmatch).</summary>
    /// <param name="pText">Subject.</param>
    /// <param name="pPattern">Pattern.</param>
    /// <returns>True when it matches.</returns>
    class function Cm(const pText, pPattern: string): Boolean;
    /// <summary>The numbers of the lint findings of one rule whose message matches a pattern, from `lint --json` stdout.</summary>
    /// <param name="pJson">Stdout of the lint run (a JSON array).</param>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pKey">Item field to return (start_line) or '' to return the first regex group of the message.</param>
    /// <param name="pMsgPattern">Pattern with one group applied to the message when pKey is empty.</param>
    /// <param name="pCount">Receives the number of findings in the whole array (0 when the text is no JSON array).</param>
    /// <returns>The values, lower-cased, one per finding of the rule.</returns>
    class function LintValues(const pJson, pRule, pKey, pMsgPattern: string; out pCount: Integer): TArray<string>;
    /// <summary>Writes one naming-autofix case (source, config), indexes it into its own database and runs lint-all --fix with one rule.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pDir">Case folder inside the scratch folder.</param>
    /// <param name="pFile">Unit file name (written to the src subfolder of pDir).</param>
    /// <param name="pText">Unit text.</param>
    /// <param name="pCfg">drag-lint-lint.json text.</param>
    /// <param name="pRule">The rule id.</param>
    /// <param name="pApply">Pass --apply.</param>
    /// <param name="pExit">Receives the exit code of lint-all.</param>
    /// <returns>The merged output of lint-all.</returns>
    class function RunCase(pFx: TC4Fx; const pDir, pFile, pText, pCfg, pRule: string; pApply: Boolean; out pExit: Integer): string;
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions;

class function TT2g.JEsc(const pText: string): string;
begin
  Result:= pText.Replace('\', '\\').Replace('"', '\"');
end;

class function TT2g.Eng(pFx: TC4Fx; const pArgs: array of string): TDLRunResult;
begin
  Result:= TDLEngine.Run(pArgs, pFx.Work);
end;

class function TT2g.ReadJson(const pPath: string): TJSONValue;
begin
  Result:= TJSONObject.ParseJSONValue(TFile.ReadAllText(pPath, TEncoding.UTF8));
end;

class function TT2g.Section(pRoot: TJSONValue; const pName: string): TJSONObject;
begin
  Result:= nil;
  var Secs: TJSONValue:= (if pRoot = nil then nil else pRoot.FindValue('indexes.sections'));
  if Secs is TJSONArray then
    for var V: TJSONValue in TJSONArray(Secs) do
      if (V is TJSONObject) and SameText(C4Str(V, 'name'), pName) then
        Exit(TJSONObject(V));
end;

class function TT2g.HasBom(const pBytes: TBytes): Boolean;
begin
  Result:= (Length(pBytes) >= 3) and (pBytes[0] = $EF) and (pBytes[1] = $BB) and (pBytes[2] = $BF);  // dl:ok magic-literal@738e -- REVIEWED 2026-12-03 DTEST2g: test fixture value copied from the PowerShell runner (a line, column, byte or count the check pins)
end;

class function TT2g.HasLoneLf(const pBytes: TBytes): Boolean;
begin
  Result:= False;
  for var I: Integer:= 0 to High(pBytes) do
    if (pBytes[I] = 10) and ((I = 0) or (pBytes[I - 1] <> 13)) then  // dl:ok magic-literal@741a -- REVIEWED 2026-12-03 DTEST2g: test fixture value copied from the PowerShell runner (a line, column, byte or count the check pins)
      Exit(True);
end;

class function TT2g.Cm(const pText, pPattern: string): Boolean;
begin
  Result:= C4Cnt(pText, pPattern) > 0;
end;

class function TT2g.RunCase(pFx: TC4Fx; const pDir, pFile, pText, pCfg, pRule: string; pApply: Boolean; out pExit: Integer): string;  // dl:ok too-many-parameters@f3de -- REVIEWED 2026-12-03 DTEST2g: one fixed-shape call-site helper, a record would only add noise
begin
  pFx.Put(pDir + '\src\' + pFile, pText);
  pFx.Put(pDir + '\drag-lint-lint.json', pCfg);
  pFx.Run(['index', pFx.P(pDir + '\src'), '--db', pFx.P(pDir + '\naming.sqlite')]);
  var Args: TArray<string>:= ['lint-all', '--db', pFx.P(pDir + '\naming.sqlite'), '--config', pFx.P(pDir + '\drag-lint-lint.json'), '--rule', pRule, '--fix'];
  if pApply then
    Args:= Args + ['--apply'];
  Args:= Args + ['--quiet'];
  var R: TC4Res:= pFx.Run(Args);
  pExit:= R.Code;
  Result:= R.Out;
end;

class function TT2g.LintValues(const pJson, pRule, pKey, pMsgPattern: string; out pCount: Integer): TArray<string>;
begin
  Result:= nil;
  pCount:= 0;
  var B: Integer:= pJson.IndexOf('[');
  var J: TJSONValue:= (if B < 0 then nil else TJSONObject.ParseJSONValue(pJson.Substring(B)));
  try
    if J is TJSONArray then
    begin
      pCount:= TJSONArray(J).Count;
      for var V: TJSONValue in TJSONArray(J) do
        if SameText(C4Str(V, 'rule'), pRule) then
          Result:= Result + [(if pKey <> '' then C4Str(V, pKey) else TRegEx.Match(C4Str(V, 'message'), pMsgPattern).Groups[1].Value.ToLower)];
    end;
  finally
    J.Free;
  end;
end;

class function TT2g.LineOf(const pText, pLine: string): Integer;
begin
  Result:= 0;
  var Lines: TArray<string>:= pText.Replace(#13#10, #10).Split([#10]);
  for var I: Integer:= 0 to High(Lines) do
    if Lines[I] = pLine then
      Exit(I + 1);
end;

end.
