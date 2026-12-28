unit DLT.T2c1.Common;

/// <summary>Shared helpers of the DTEST2c helper-1 twins: stage text fixtures from this area's
/// fixtures folder into a scratch work folder, read the lines a rule fired on from lint text
/// output, and locate fixture statements by their trimmed text.</summary>
/// <remarks>Fixture files carry a .txt suffix (so no source tool treats them as Delphi units);
/// Stage strips it. Scratch folders come from TDLWorkDir (under the DLT.Temp run root).</remarks>

interface

uses
  System.JSON;

type
  /// <summary>Static helpers for the t2c1 twins.</summary>
  TT2c = class
  public
    /// <summary>Makes a scratch work folder with a src subfolder holding fixtures of this area.</summary>
    /// <param name="pTag">Readable tag for the scratch folder.</param>
    /// <param name="pFixtures">File names inside areas\t2c1\fixtures, including the .txt suffix; the suffix is dropped in src.</param>
    /// <param name="pSrc">Out: the src folder.</param>
    /// <returns>The work folder (caller drops it with TDLWorkDir.Drop).</returns>
    class function Stage(const pTag: string; const pFixtures: array of string; out pSrc: string): string;
    /// <summary>Line numbers on which a rule fired, from `lint` text output.</summary>
    /// <param name="pText">Lint text output (stdout plus stderr).</param>
    /// <param name="pRule">Rule id.</param>
    /// <returns>The distinct line numbers, ascending.</returns>
    class function Fired(const pText, pRule: string): TArray<Integer>;
    /// <summary>Tells whether a line number is in a list.</summary>
    /// <param name="pLines">The list.</param>
    /// <param name="pLine">The line.</param>
    /// <returns>True when present.</returns>
    class function Has(const pLines: TArray<Integer>; pLine: Integer): Boolean;
    /// <summary>The 1-based line whose trimmed text equals a needle.</summary>
    /// <param name="pPath">Source file.</param>
    /// <param name="pNeedle">Trimmed line text to find.</param>
    /// <returns>The first matching line number; -1 when absent.</returns>
    class function LineOf(const pPath, pNeedle: string): Integer;
    /// <summary>The 1-based line holding a { MARK } comment marker.</summary>
    /// <param name="pPath">Source file.</param>
    /// <param name="pMark">Marker name between the braces.</param>
    /// <returns>The line number; -1 when absent.</returns>
    class function MarkLine(const pPath, pMark: string): Integer;
    /// <summary>Joins integers for an assertion message.</summary>
    /// <param name="pLines">The numbers.</param>
    /// <returns>Comma-joined text; '(none)' when empty.</returns>
    class function Show(const pLines: TArray<Integer>): string;
    /// <summary>Runs `lint --json --rules-dir rules\ ...extra... tests\lint\&lt;file&gt;` in-process (repo-relative paths) and parses the bare findings array.</summary>
    /// <param name="pFile">File name inside tests\lint.</param>
    /// <param name="pExtra">Extra arguments placed before the file.</param>
    /// <param name="pWork">Working directory for the call.</param>
    /// <returns>The parsed array (caller frees); nil when stdout holds no array.</returns>
    class function LintJson(const pFile: string; const pExtra: array of string; const pWork: string): TJSONArray;
    /// <summary>Counts the findings of one rule in a parsed findings array.</summary>
    /// <param name="pArr">The findings array.</param>
    /// <param name="pRule">Rule id.</param>
    /// <returns>The number of findings whose rule equals pRule.</returns>
    class function CountRule(pArr: TJSONArray; const pRule: string): Integer;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  FIXTURE_DIR = 'tests\dltester\areas\t2c1\fixtures';

class function TT2c.Stage(const pTag: string; const pFixtures: array of string; out pSrc: string): string;  // dl:ok duplicate-code@c20c -- REVIEWED 2026-12-04 DLINT: parallel test scenarios with the same arrange/run/assert shape, each reading against its own fixture text; a shared helper would move the per-test setup away from the assertion it explains
begin
  Result:= TDLWorkDir.New(pTag);
  pSrc:= TPath.Combine(Result, 'src');
  TDirectory.CreateDirectory(pSrc);
  for var F: string in pFixtures do
    TFile.Copy(TDLPaths.Repo(TPath.Combine(FIXTURE_DIR, F)), TPath.Combine(pSrc, TPath.GetFileNameWithoutExtension(F)), True);
end;

class function TT2c.Fired(const pText, pRule: string): TArray<Integer>;
begin
  var Seen: TList<Integer>:= TList<Integer>.Create;
  try
    { --json has every finding; the text of lint-all joins equal ones of a file since 2.11 }
    var Finding: string:= if pText.Contains('"start_line"') then '"rule":\s*"' + TRegEx.Escape(pRule) + '"[^{}]*?"start_line":\s*(\d+)'
      else ':(\d+):\d+\s+\[\w+\]\s+' + TRegEx.Escape(pRule) + ':';
    for var M: TMatch in TRegEx.Matches(pText, Finding) do
    begin
      var N: Integer:= StrToInt(M.Groups[1].Value);
      if not Seen.Contains(N) then
        Seen.Add(N);
    end;
    Seen.Sort;
    Result:= Seen.ToArray;
  finally
    Seen.Free;
  end;
end;

class function TT2c.Has(const pLines: TArray<Integer>; pLine: Integer): Boolean;
begin
  Result:= False;
  for var L: Integer in pLines do
    if L = pLine then
      Exit(True);
end;

class function TT2c.LineOf(const pPath, pNeedle: string): Integer;
begin
  Result:= -1;
  var N: Integer:= 0;
  for var L: string in TFile.ReadAllLines(pPath) do
  begin
    Inc(N);
    if L.Trim = pNeedle then
      Exit(N);
  end;
end;

class function TT2c.MarkLine(const pPath, pMark: string): Integer;
begin
  Result:= -1;
  var N: Integer:= 0;
  for var L: string in TFile.ReadAllLines(pPath) do
  begin
    Inc(N);
    if L.Contains('{ ' + pMark + ' }') then
      Exit(N);
  end;
end;

class function TT2c.Show(const pLines: TArray<Integer>): string;
begin
  Result:= '';
  for var L: Integer in pLines do
    Result:= Result + (if Result = '' then '' else ',') + IntToStr(L);
  if Result = '' then
    Result:= '(none)';
end;

class function TT2c.LintJson(const pFile: string; const pExtra: array of string; const pWork: string): TJSONArray;
begin
  var Args: TArray<string>:= ['lint', '--json', '--rules-dir', TDLPaths.Repo('rules')];
  for var A: string in pExtra do
    Args:= Args + [A];
  Args:= Args + [TDLPaths.Repo('tests\lint\' + pFile)];
  var Raw: string:= TDLEngine.Run(Args, pWork).StdOut;
  var B: Integer:= Raw.IndexOf('[');
  Result:= nil;
  if B >= 0 then
    Result:= TJSONObject.ParseJSONValue(Raw.Substring(B)) as TJSONArray;
end;

class function TT2c.CountRule(pArr: TJSONArray; const pRule: string): Integer;
begin
  Result:= 0;
  for var F: TJSONValue in pArr do
    if (F as TJSONObject).GetValue<string>('rule') = pRule then
      Inc(Result);
end;

end.
