unit DRagLint.Lint.IndexRuleServed;

/// <summary>The rules of your own for one answer of a server that lints a file or a folder (the MCP tool lint).</summary>

interface

uses
  System.SysUtils,
  DRagLint.Core.Model;

const
  /// <summary>Milliseconds all rules on one index may take together for one answer of the MCP server.</summary>
  INDEX_RULES_MCP_MS = 10000;

/// <summary>Runs the rules on one index and keeps what lies in the linted file or folder.</summary>
/// <param name="pDbPath">The index, read only. Rules of its project run only when the user has allowed them.</param>
/// <param name="pPath">The linted file or folder.</param>
/// <param name="pKeep">Asked with a rule id and whether the rule is on by itself: does the configuration keep it?</param>
/// <returns>The findings. What a rule could not answer, and rules that are not allowed, are notices (RuleSkipFindings).</returns>
/// <exception cref="Exception">The index itself cannot be read.</exception>
function ServedIndexRuleFindings(const pDbPath, pPath: string; const pKeep: TFunc<string, Boolean, Boolean>): TArray<TLintFinding>;

implementation

uses
  System.StrUtils,
  System.IOUtils,
  DRagLint.Lint.IndexRule,
  DRagLint.Lint.IndexRuleFile,
  DRagLint.Lint.IndexRuleRun;

function ServedIndexRuleFindings(const pDbPath, pPath: string; const pKeep: TFunc<string, Boolean, Boolean>): TArray<TLintFinding>;
begin
  Result:= nil;
  TIndexRuleSet.UseFolders(TIndexRuleSet.ProjectFolder(pDbPath, '', ''), TPath.Combine(ExtractFilePath(ParamStr(0)), 'rules'));
  var Wanted: TArray<string>:= nil;
  for var Rule: TIndexRule in TIndexRuleSet.All + TIndexRuleSet.NotAllowed do
    if pKeep(Rule.Id, Rule.Enabled) then Wanted:= Wanted + [Rule.Id];
  if Length(Wanted) = 0 then Exit;

  var Target: string:= ExcludeTrailingPathDelimiter(TPath.GetFullPath(pPath));
  var Below: string:= if TDirectory.Exists(Target) then IncludeTrailingPathDelimiter(Target) else '';
  var Run: TIndexRuleRun:= TIndexRuleRun.Create(pDbPath, INDEX_RULES_MCP_MS);
  try
    for var Finding: TLintFinding in Run.Findings(function(pId: string): Boolean begin Result:= MatchText(pId, Wanted); end, if Below = '' then Target else '') do
      if (Below = '') or StartsText(Below, Finding.FilePath) then Result:= Result + [Finding];
  finally
    Run.Free;
  end;
end;

end.