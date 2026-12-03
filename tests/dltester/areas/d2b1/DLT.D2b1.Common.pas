unit DLT.D2b1.Common;

/// <summary>Shared helpers of the DTEST2b helper-1 twins: stage text fixtures from this area's
/// fixtures folder, lint a file in-process, read `lint-all --format json` findings, and check
/// TRIGGER-* / CONTROL-* markers.</summary>
/// <remarks>Fixture files carry a .txt suffix (so no source tool treats them as Delphi units);
/// Stage strips it. Every call runs in-process through TDLEngine: one Run at a time.</remarks>

interface

uses
  DLT.Json;

type
  /// <summary>Static helpers for the d2b1 twins.</summary>
  TD2b = class
  public
    /// <summary>Makes a scratch work folder with a src subfolder holding fixtures of this area.</summary>
    /// <param name="pTag">Readable tag for the scratch folder.</param>
    /// <param name="pFixtures">File names inside areas\d2b1\fixtures, including the .txt suffix; the suffix is dropped in src.</param>
    /// <param name="pSrc">Out: the src folder.</param>
    /// <returns>The work folder (caller drops it with TDLWorkDir.Drop).</returns>
    class function Stage(const pTag: string; const pFixtures: array of string; out pSrc: string): string;
    /// <summary>Runs `lint &lt;pFile&gt; ...` in-process and returns stdout plus stderr.</summary>
    /// <param name="pFile">File to lint.</param>
    /// <param name="pWork">Working directory for the call.</param>
    /// <param name="pExtra">Extra arguments after the file.</param>
    /// <returns>The captured text.</returns>
    class function Lint(const pFile, pWork: string; const pExtra: array of string): string;
    /// <summary>Line numbers of the findings of one rule in one file, from lint text output.</summary>
    /// <param name="pText">Lint text output.</param>
    /// <param name="pLeaf">File name (leaf) the finding line must name.</param>
    /// <param name="pRule">Rule id.</param>
    /// <returns>The line numbers in output order.</returns>
    class function LinesOf(const pText, pLeaf, pRule: string): TArray<Integer>;
    /// <summary>Tells whether a line number is in a list.</summary>
    /// <param name="pLines">The list.</param>
    /// <param name="pLine">The line.</param>
    /// <returns>True when present.</returns>
    class function HasLine(const pLines: TArray<Integer>; pLine: Integer): Boolean;
    /// <summary>The 1-based line of a marker comment such as // TRIGGER-WRITER in a file.</summary>
    /// <param name="pPath">Source file.</param>
    /// <param name="pMarker">Marker name, e.g. TRIGGER-WRITER.</param>
    /// <returns>The line number; 0 when the marker is absent.</returns>
    class function MarkerLine(const pPath, pMarker: string): Integer;
    /// <summary>Asserts that a marker line fired (TRIGGER-*) or stayed silent (CONTROL-*).</summary>
    /// <param name="pPath">The fixture file.</param>
    /// <param name="pMarker">Marker name; its prefix decides the expectation.</param>
    /// <param name="pHits">Lines on which the rule fired.</param>
    class procedure AssertMarker(const pPath, pMarker: string; const pHits: TArray<Integer>);
    /// <summary>Runs `lint-all --db --rule --format json` and returns the findings of that rule.</summary>
    /// <param name="pDb">Index database.</param>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pWork">Working directory for the call.</param>
    /// <returns>The findings of the rule only.</returns>
    class function LintAll(const pDb, pRule, pWork: string): TArray<TDLFinding>;
    /// <summary>Joins integers for an assertion message.</summary>
    /// <param name="pLines">The numbers.</param>
    /// <returns>Comma-joined text.</returns>
    class function Show(const pLines: TArray<Integer>): string;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DUnitX.TestFramework,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  FIXTURE_DIR = 'tests\dltester\areas\d2b1\fixtures';

class function TD2b.Stage(const pTag: string; const pFixtures: array of string; out pSrc: string): string;
begin
  Result:= TDLWorkDir.New(pTag);
  pSrc:= TPath.Combine(Result, 'src');
  TDirectory.CreateDirectory(pSrc);
  for var F: string in pFixtures do
    TFile.Copy(TDLPaths.Repo(TPath.Combine(FIXTURE_DIR, F)), TPath.Combine(pSrc, TPath.GetFileNameWithoutExtension(F)), True);
end;

class function TD2b.Lint(const pFile, pWork: string; const pExtra: array of string): string;
begin
  var Args: TArray<string>:= ['lint', pFile];
  for var A: string in pExtra do
    Args:= Args + [A];
  Result:= TDLEngine.Run(Args, pWork).Both;
end;

class function TD2b.LinesOf(const pText, pLeaf, pRule: string): TArray<Integer>;
begin
  Result:= nil;
  var Pat: string:= '\\' + TRegEx.Escape(pLeaf) + ':(\d+):\d+\s+\[\w+\]\s+' + TRegEx.Escape(pRule) + ':';
  for var M: TMatch in TRegEx.Matches(pText, Pat) do
    Result:= Result + [StrToInt(M.Groups[1].Value)];
end;

class function TD2b.HasLine(const pLines: TArray<Integer>; pLine: Integer): Boolean;
begin
  Result:= False;
  for var L: Integer in pLines do
    if L = pLine then
      Exit(True);
end;

class function TD2b.MarkerLine(const pPath, pMarker: string): Integer;
begin
  Result:= 0;
  var N: Integer:= 0;
  for var L: string in TFile.ReadAllLines(pPath) do
  begin
    Inc(N);
    if TRegEx.IsMatch(L, '//\s*' + TRegEx.Escape(pMarker) + '(?![A-Z])') then
      Exit(N);
  end;
end;

class procedure TD2b.AssertMarker(const pPath, pMarker: string; const pHits: TArray<Integer>);
begin
  var Line: Integer:= MarkerLine(pPath, pMarker);
  Assert.IsTrue(Line > 0, 'marker ' + pMarker + ' is in the fixture');
  var Fired: Boolean:= HasLine(pHits, Line);
  if pMarker.StartsWith('TRIGGER-') then
    Assert.IsTrue(Fired, Format('%s must fire (line %d); fired at: %s', [pMarker, Line, Show(pHits)]))
  else
    Assert.IsFalse(Fired, Format('%s must stay silent (line %d); fired at: %s', [pMarker, Line, Show(pHits)]));
end;

class function TD2b.LintAll(const pDb, pRule, pWork: string): TArray<TDLFinding>;
begin
  Result:= nil;
  var Raw: string:= TDLEngine.Run(['lint-all', '--db', pDb, '--rule', pRule, '--format', 'json'], pWork).StdOut;
  var B: Integer:= Raw.IndexOf('[');
  if B < 0 then
    Exit;
  for var F: TDLFinding in TDLJson.Findings(Raw.Substring(B)).Items do
    if F.Rule = pRule then
      Result:= Result + [F];
end;

class function TD2b.Show(const pLines: TArray<Integer>): string;
begin
  Result:= '';
  for var L: Integer in pLines do
    Result:= Result + (if Result = '' then '' else ',') + IntToStr(L);
  if Result = '' then
    Result:= '(none)';
end;

end.
