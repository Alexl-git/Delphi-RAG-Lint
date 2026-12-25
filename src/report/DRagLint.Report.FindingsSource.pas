unit DRagLint.Report.FindingsSource;

{ drag-lint 2.8 -- lane RISK28: where a report gets the lint findings from. An index holds none (a finding exists only while
  lint runs), so they come from a lint-all --json document or from a lint-all run started here. Used by `ask findings-map`
  and `metrics --repair-order`. }

interface

uses
  System.SysUtils, System.JSON;

type
  /// <summary>The findings could not be had; the message says why, as a clause without the name of the report.</summary>
  EFindingsSource = class(Exception);

/// <summary>Reads a document that lint-all --json wrote.</summary>
/// <param name="pPath">The file.</param>
/// <returns>The findings; the caller owns the array.</returns>
/// <exception cref="EFindingsSource">The file does not exist or holds no findings array.</exception>
function ReadFindingsDocument(const pPath: string): TJSONArray;

/// <summary>Runs lint-all on an index with this same engine, as a child process, and reads its answer.</summary>
/// <param name="pDbPath">The index. The run finds the config of its project itself, so exclude_paths and the filter for
/// third-party code apply.</param>
/// <param name="pConfig">A drag-lint-lint.json to use instead; '' = the project's own.</param>
/// <param name="pNote">What the run said when a rule was skipped (exit 2 with an answer); '' otherwise.</param>
/// <returns>The findings; the caller owns the array.</returns>
/// <exception cref="EFindingsSource">The run did not start, took over 30 minutes, failed, or wrote no findings array.</exception>
function RunLintAllFindings(const pDbPath, pConfig: string; out pNote: string): TJSONArray;

implementation

uses
  System.IOUtils, DRagLint.Charts.Process, DRagLint.Storage.FileMembership { DlOnlyActive: the child inherits --dl-only };

const
  LINT_TIMEOUT_MS = 30 * 60 * 1000;
  LINT_EXIT_RULE_SKIPPED = 2; { with an answer on stdout: a rule failed on a file; without one: a usage error }

{ The parsed array; anything else is freed here and refused. }
function ParseFindings(const pText, pWhat: string): TJSONArray;
begin
  var Value:= TJSONObject.ParseJSONValue(pText);
  if Value is TJSONArray then
    Exit(TJSONArray(Value));
  Value.Free;
  raise EFindingsSource.Create(pWhat + ' is not a lint-all --json findings array ' +
    '(a bare JSON array of {rule, severity, file_path, ...}); write one with: drag-lint lint-all --db <idx> --json > f.json');
end;

function ReadFindingsDocument(const pPath: string): TJSONArray;
begin
  if not TFile.Exists(pPath) then
    raise EFindingsSource.CreateFmt('cannot read the findings document "%s" (no such file)', [pPath]);
  Result:= ParseFindings(TFile.ReadAllText(pPath, TEncoding.UTF8).Trim, pPath);
end;

function RunLintAllFindings(const pDbPath, pConfig: string; out pNote: string): TJSONArray;
var
  Run: TProcessResult;
begin
  pNote:= '';
  var Line:= QuoteArg(ParamStr(0)) + ' lint-all --db ' + QuoteArg(pDbPath) + ' --json';
  if pConfig <> '' then
    Line:= Line + ' --config ' + QuoteArg(pConfig);
  if DlOnlyActive then
    Line:= Line + ' --dl-only'; { 2.4: a report of a --dl-only run reads no DelphiLSP data either }
  if not RunCapture(Line, '', LINT_TIMEOUT_MS, Run) then
    raise EFindingsSource.Create('cannot start lint-all: ' + Line);
  var At:= Run.StdOut.IndexOf('[');
  if Run.TimedOut or (Run.ExitCode < 0) or (Run.ExitCode > LINT_EXIT_RULE_SKIPPED) or ((Run.ExitCode = LINT_EXIT_RULE_SKIPPED) and (At < 0)) then
    raise EFindingsSource.CreateFmt('lint-all did not run (exit %d%s): %s',
      [Run.ExitCode, if Run.TimedOut then ', timed out' else '', Run.StdErr.Trim]);
  if At < 0 then
    raise EFindingsSource.Create('lint-all wrote no findings array: ' + Run.StdOut.Trim);
  Result:= ParseFindings(Run.StdOut.Substring(At), 'the lint-all output');
  if Run.ExitCode = LINT_EXIT_RULE_SKIPPED then
    pNote:= 'lint-all skipped a rule on a file, so findings can be missing: ' + Run.StdErr.Trim;
end;

end.
