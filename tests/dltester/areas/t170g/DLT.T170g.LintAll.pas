unit DLT.T170g.LintAll;

/// <summary>Shared helpers of the two lint-all twins of the t170g area (TESTCONVG, 1.70): a one-section manifest index of a scratch source folder, and
/// the finding-line parsing of the text report.</summary>
/// <remarks>Only the scratch folder handed in is written; the DB is a scratch DB under it. Category t170g.</remarks>

interface

type
  /// <summary>Helpers of the lint-all twins.</summary>
  TLA170 = class
  public
    /// <summary>Writes a one-section manifest beside the source folder and runs `index --all --config ... --only ... --jobs 1`.</summary>
    /// <param name="pExe">The engine under test.</param>
    /// <param name="pWork">The scratch folder; its src subfolder holds the sources.</param>
    /// <param name="pSection">The section name.</param>
    /// <param name="pDbFile">The DB file name under out\.</param>
    /// <returns>The DB path, or empty when the index produced none.</returns>
    class function IndexSection(const pExe, pWork, pSection, pDbFile: string): string;
    /// <summary>The lines of a report that look like a finding (path:line:col [severity] ...), the runner's FindingLines.</summary>
    /// <param name="pText">The report text.</param>
    /// <returns>The matching lines.</returns>
    class function FindingLines(const pText: string): TArray<string>;
    /// <summary>The distinct sorted rule ids of the findings of a report (the runner's RulesIn).</summary>
    /// <param name="pText">The report text.</param>
    /// <returns>The rule ids.</returns>
    class function RulesIn(const pText: string): TArray<string>;
    /// <summary>True when an id is in a list.</summary>
    /// <param name="pList">The ids.</param>
    /// <param name="pId">The id.</param>
    /// <returns>True when present (ordinal, case-sensitive like -contains on lower-case ids).</returns>
    class function Has(const pList: TArray<string>; const pId: string): Boolean;
    /// <summary>The ids of a list that are not in an allowed set.</summary>
    /// <param name="pList">The ids.</param>
    /// <param name="pAllowed">The allowed ids.</param>
    /// <returns>The others.</returns>
    class function Others(const pList, pAllowed: TArray<string>): TArray<string>;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.WorkDir;

const
  CTimeoutMs = 600000;

class function TLA170.IndexSection(const pExe, pWork, pSection, pDbFile: string): string;
begin
  var Cfg: string:= TPath.Combine(pWork, 'manifest.drag-lint.json');
  TDLWorkDir.WriteAsciiCrlf(Cfg, '{'#10 +
    '  "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 },'#10 +
    '  "indexes": { "outDir": "out", "sections": [ { "name": "' + pSection + '", "db": "' + pDbFile + '", "include": ["src"] } ] }'#10 + '}');
  TDLProcess.Run(pExe, ['index', '--all', '--config', Cfg, '--only', pSection, '--jobs', '1'], pWork, CTimeoutMs);
  Result:= TPath.Combine(pWork, 'out\' + pDbFile);
  if not TFile.Exists(Result) then
    Result:= '';
end;

class function TLA170.FindingLines(const pText: string): TArray<string>;
begin
  Result:= nil;
  for var L: string in pText.Replace(#13#10, #10).Split([#10]) do
    if TRegEx.IsMatch(L, '^\S.*:\d+:\d+\s+\[') then
      Result:= Result + [L];
end;

class function TLA170.RulesIn(const pText: string): TArray<string>;
begin
  var Seen: TList<string>:= TList<string>.Create;
  try
    for var L: string in FindingLines(pText) do
    begin
      var M: TMatch:= TRegEx.Match(L, '\]\s+([a-z0-9-]+):');
      if M.Success and not Seen.Contains(M.Groups[1].Value) then
        Seen.Add(M.Groups[1].Value);
    end;
    Seen.Sort;
    Result:= Seen.ToArray;
  finally
    Seen.Free;
  end;
end;

class function TLA170.Has(const pList: TArray<string>; const pId: string): Boolean;
begin
  Result:= False;
  for var S: string in pList do
    if SameText(S, pId) then
      Exit(True);
end;

class function TLA170.Others(const pList, pAllowed: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var S: string in pList do
    if not Has(pAllowed, S) then
      Result:= Result + [S];
end;

end.
