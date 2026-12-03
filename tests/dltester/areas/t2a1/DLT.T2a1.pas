unit DLT.T2a1;

/// <summary>Shared helpers of the t2a1 twins (DTEST2a helper 1, tests\autotest runners): fixture writing,
/// `lint --json` parsing, routine attribution of a finding line, sql/JSON access.</summary>
/// <remarks>Every engine call runs in-process through TDLEngine unless a twin says otherwise. One call at a time.</remarks>

interface

uses
  System.SysUtils,
  System.JSON,
  DLT.Json;

type
  /// <summary>Static helpers for the t2a1 twins.</summary>
  TT2a1 = class
  public
    /// <summary>Writes 7-bit ASCII text with CRLF line ends (LF or CRLF input).</summary>
    /// <param name="pPath">Target file; its folder must exist.</param>
    /// <param name="pText">The text.</param>
    class procedure Put(const pPath, pText: string);
    /// <summary>Writes lines joined with CRLF plus a final CRLF as 7-bit ASCII.</summary>
    /// <param name="pPath">Target file.</param>
    /// <param name="pLines">The lines.</param>
    class procedure PutLines(const pPath: string; const pLines: array of string);
    /// <summary>Reads a file as ANSI text.</summary>
    /// <param name="pPath">The file.</param>
    /// <returns>The text.</returns>
    class function Get(const pPath: string): string;
    /// <summary>Reads a file as lines.</summary>
    /// <param name="pPath">The file.</param>
    /// <returns>The lines without terminators.</returns>
    class function GetLines(const pPath: string): TArray<string>;
    /// <summary>1-based number of the first line that contains a needle.</summary>
    /// <param name="pLines">The lines.</param>
    /// <param name="pNeedle">Substring, case-sensitive.</param>
    /// <returns>The line number, or -1.</returns>
    class function LineOf(const pLines: TArray<string>; const pNeedle: string): Integer;
    /// <summary>1-based number of the LAST line that contains a needle.</summary>
    /// <param name="pLines">The lines.</param>
    /// <param name="pNeedle">Substring, case-sensitive.</param>
    /// <returns>The line number, or -1.</returns>
    class function LastLineOf(const pLines: TArray<string>; const pNeedle: string): Integer;
    /// <summary>Runs `lint &lt;file&gt; --json` in-process and parses it.</summary>
    /// <param name="pFile">The file.</param>
    /// <param name="pWork">Working directory.</param>
    /// <param name="pExtra">Extra arguments after the file.</param>
    /// <returns>The findings (Parsed = False when the output held no JSON array).</returns>
    class function LintJson(const pFile, pWork: string; const pExtra: array of string): TDLFindings;
    /// <summary>Name of the procedure/function whose header is the nearest one at or above a line.</summary>
    /// <param name="pLines">The source lines.</param>
    /// <param name="pLine">1-based line.</param>
    /// <returns>The routine name, or ''.</returns>
    class function RoutineOf(const pLines: TArray<string>; pLine: Integer): string;
    /// <summary>True when a finding of a rule sits inside a routine.</summary>
    /// <param name="pFs">The findings.</param>
    /// <param name="pLines">The source lines of the linted file.</param>
    /// <param name="pRoutine">Routine name (case-insensitive).</param>
    /// <param name="pRule">Rule id.</param>
    /// <returns>Whether such a finding exists.</returns>
    class function HasIn(const pFs: TDLFindings; const pLines: TArray<string>; const pRoutine, pRule: string): Boolean;
    /// <summary>Parses the first JSON value of a text (skips any text before the first brace or bracket).</summary>
    /// <param name="pText">Captured output.</param>
    /// <returns>The value (caller frees), or nil.</returns>
    class function ParseJson(const pText: string): TJSONValue;
    /// <summary>Shorthand: a JSON object's string value ('' when absent).</summary>
    /// <param name="pObj">The object (may be nil).</param>
    /// <param name="pKey">Key.</param>
    /// <returns>The value as text.</returns>
    class function Str(pObj: TJSONValue; const pKey: string): string;
    /// <summary>Navigates a JSON value by a dotted path with optional [index] steps (e.g. 'units[1].refused').</summary>
    /// <param name="pV">Root value (may be nil).</param>
    /// <param name="pPath">The path.</param>
    /// <returns>The value (owned by the root), or nil when a step is missing.</returns>
    class function Path(pV: TJSONValue; const pPath: string): TJSONValue;
    /// <summary>The text of a JSON path ('true'/'false'/number/string), or '&lt;missing&gt;'.</summary>
    /// <param name="pV">Root value (may be nil).</param>
    /// <param name="pPath">The path as for Path.</param>
    /// <returns>The value text.</returns>
    class function PathStr(pV: TJSONValue; const pPath: string): string;
    /// <summary>Hex hash of a file (MD5) for byte-identity checks.</summary>
    /// <param name="pPath">The file.</param>
    /// <returns>The hash text.</returns>
    class function HashOf(const pPath: string): string;
  end;

implementation

uses
  System.Classes,
  System.Hash,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine;

class procedure TT2a1.Put(const pPath, pText: string);
begin
  TFile.WriteAllText(pPath, pText.Replace(#13#10, #10).Replace(#10, #13#10), TEncoding.ASCII);
end;

class procedure TT2a1.PutLines(const pPath: string; const pLines: array of string);
begin
  var Txt: string:= '';
  for var L: string in pLines do
    Txt:= Txt + L + #13#10;
  TFile.WriteAllText(pPath, Txt, TEncoding.ASCII);
end;

class function TT2a1.Get(const pPath: string): string;
begin
  Result:= TFile.ReadAllText(pPath, TEncoding.ANSI);
end;

class function TT2a1.GetLines(const pPath: string): TArray<string>;
begin
  Result:= Get(pPath).Replace(#13#10, #10).Split([#10]);
  if (Length(Result) > 0) and (Result[High(Result)] = '') then
    SetLength(Result, Length(Result) - 1);
end;

class function TT2a1.LineOf(const pLines: TArray<string>; const pNeedle: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Contains(pNeedle) then
      Exit(I + 1);
end;

class function TT2a1.LastLineOf(const pLines: TArray<string>; const pNeedle: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Contains(pNeedle) then
      Result:= I + 1;
end;

class function TT2a1.LintJson(const pFile, pWork: string; const pExtra: array of string): TDLFindings;
begin
  var Args: TArray<string>:= ['lint', pFile, '--json'];
  for var A: string in pExtra do
    Args:= Args + [A];
  var Raw: string:= TDLEngine.Run(Args, pWork).StdOut;
  var B: Integer:= Raw.IndexOf('[');
  Result:= (if B < 0 then Default(TDLFindings) else TDLJson.Findings(Raw.Substring(B)));
end;

class function TT2a1.RoutineOf(const pLines: TArray<string>; pLine: Integer): string;
begin
  Result:= '';
  for var I: Integer:= pLine - 1 downto 0 do
  begin
    var M: TMatch:= TRegEx.Match(pLines[I], '^\s*(procedure|function)\s+(\w+)', [roIgnoreCase]);
    if M.Success then
      Exit(M.Groups[2].Value);
  end;
end;

class function TT2a1.HasIn(const pFs: TDLFindings; const pLines: TArray<string>; const pRoutine, pRule: string): Boolean;
begin
  Result:= False;
  for var F: TDLFinding in pFs.Items do
    if (F.Rule = pRule) and SameText(RoutineOf(pLines, F.StartLine), pRoutine) then
      Exit(True);
end;

class function TT2a1.ParseJson(const pText: string): TJSONValue;
begin
  var B: Integer:= pText.IndexOfAny(['{', '[']);
  if B < 0 then
    Exit(nil);
  Result:= TJSONObject.ParseJSONValue(pText.Substring(B));
end;

class function TT2a1.Str(pObj: TJSONValue; const pKey: string): string;
begin
  Result:= '';
  if pObj is TJSONObject then
  begin
    var V: TJSONValue:= TJSONObject(pObj).GetValue(pKey);
    if V <> nil then
      Result:= V.Value;
  end;
end;

class function TT2a1.Path(pV: TJSONValue; const pPath: string): TJSONValue;
begin
  Result:= pV;
  for var Step: string in pPath.Split(['.']) do
  begin
    if Result = nil then
      Exit(nil);
    var Idx: Integer:= -1;
    var Key: string:= Step;
    var B: Integer:= Step.IndexOf('[');
    if B >= 0 then
    begin
      Key:= Step.Substring(0, B);
      Idx:= StrToIntDef(Step.Substring(B + 1, Step.IndexOf(']') - B - 1), -1);
    end;
    if Key <> '' then
      Result:= (if Result is TJSONObject then TJSONObject(Result).GetValue(Key) else nil);
    if (Result <> nil) and (Idx >= 0) then
      Result:= (if (Result is TJSONArray) and (Idx < TJSONArray(Result).Count) then TJSONArray(Result).Items[Idx] else nil);
  end;
end;

class function TT2a1.PathStr(pV: TJSONValue; const pPath: string): string;
begin
  var V: TJSONValue:= Path(pV, pPath);
  Result:= (if V = nil then '<missing>' else V.Value);
end;

class function TT2a1.HashOf(const pPath: string): string;
begin
  Result:= THashMD5.GetHashStringFromFile(pPath);
end;

end.
