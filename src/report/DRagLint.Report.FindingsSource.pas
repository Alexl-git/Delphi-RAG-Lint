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
/// <param name="pOnProgress">2.9: gets the progress lines of lint-all ("lint-all: [12/340] 3% U.pas") while it runs, which takes minutes
/// on a large project; nil = nobody listens.</param>
/// <param name="pMore">2.10: further arguments of lint-all, one item each; quoted here.</param>
/// <returns>The findings; the caller owns the array.</returns>
/// <exception cref="EFindingsSource">The run did not start, took over 30 minutes, failed, or wrote no findings array.</exception>
function RunLintAllFindings(const pDbPath, pConfig: string; out pNote: string; const pOnProgress: TProc<string> = nil; const pMore: TArray<string> = nil): TJSONArray;

/// <summary>The note of RunLintAllFindings without what it says about some files, for a report that names them itself.</summary>
/// <param name="pNote">The note.</param>
/// <param name="pPaths">The files.</param>
/// <returns>The rest; '' when it was about nothing else.</returns>
function NoteWithoutFiles(const pNote: string; const pPaths: TArray<string>): string;

implementation

uses
  System.IOUtils, System.RegularExpressions, DRagLint.Core.NameRegEx, DRagLint.Charts.Process, DRagLint.Storage.FileMembership { DlOnlyActive: the child inherits --dl-only };

const
  LINT_TIMEOUT_MS = 30 * 60 * 1000;
  LINT_EXIT_RULE_SKIPPED = 2; { with an answer on stdout: a rule failed on a file, or a file was not read; without one: a usage error }
  NOTE_START = 'lint-all skipped a rule or a file, so findings can be missing: ';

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

{ "lint-all: [12/340] 3% U.pas" and "lint-all: 95% taint": how far the run is; every other line is something it has to say }
function IsProgressLine(const pLine: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pLine, '^lint-all: (\[\d+/\d+\] )?\d+% ');
end;

{ What the run said, without the progress lines. }
function SaidBy(const pStdErr: string): string;
begin
  var Kept: TArray<string>:= nil;
  for var Line in pStdErr.Split([#10]) do
    if not IsProgressLine(Line) then Kept:= Kept + [Line];
  Result:= string.Join(#10, Kept).Trim;
end;

function RunLintAllFindings(const pDbPath, pConfig: string; out pNote: string; const pOnProgress: TProc<string>; const pMore: TArray<string>): TJSONArray;
var
  Run: TProcessResult;
begin
  pNote:= '';
  var Line:= QuoteArg(ParamStr(0)) + ' lint-all --db ' + QuoteArg(pDbPath) + ' --json';
  if pConfig <> '' then
    Line:= Line + ' --config ' + QuoteArg(pConfig);
  var More: TArray<string>:= nil;
  for var Argument in pMore do
    More:= More + [QuoteArg(Argument)];
  Line:= Line + ' ' + string.Join(' ', More);
  if DlOnlyActive then
    Line:= Line + ' --dl-only'; { 2.4: a report of a --dl-only run reads no DelphiLSP data either }
  var OnProgress:= pOnProgress;
  var OnLine: TProc<string>:= nil;
  if Assigned(OnProgress) then
    OnLine:= procedure(pLine: string)
      begin
        if IsProgressLine(pLine) then
          OnProgress(pLine);
      end;
  if not RunCapture(Line, '', LINT_TIMEOUT_MS, Run, OnLine) then
    raise EFindingsSource.Create('cannot start lint-all: ' + Line);
  var At:= Run.StdOut.IndexOf('[');
  if Run.TimedOut or (Run.ExitCode < 0) or (Run.ExitCode > LINT_EXIT_RULE_SKIPPED) or ((Run.ExitCode = LINT_EXIT_RULE_SKIPPED) and (At < 0)) then
    raise EFindingsSource.CreateFmt('lint-all did not run (exit %d%s): %s',
      [Run.ExitCode, if Run.TimedOut then ', timed out' else '', SaidBy(Run.StdErr)]);
  if At < 0 then
    raise EFindingsSource.Create('lint-all wrote no findings array: ' + Run.StdOut.Trim);
  Result:= ParseFindings(Run.StdOut.Substring(At), 'the lint-all output');
  if Run.ExitCode = LINT_EXIT_RULE_SKIPPED then
    pNote:= NOTE_START + SaidBy(Run.StdErr);
end;

function NoteWithoutFiles(const pNote: string; const pPaths: TArray<string>): string;
begin
  var Kept: TArray<string>:= nil;
  for var Line in pNote.Replace(NOTE_START, '').Split([#10]) do
  begin
    var Named:= False;
    for var Path in pPaths do
      Named:= Named or Line.ToLower.Contains(Path.ToLower + ':');
    if not Named and (Line.Trim <> '') then
      Kept:= Kept + [Line];
  end;
  Result:= if Kept = nil then '' else (if pNote.StartsWith(NOTE_START) then NOTE_START else '') + string.Join(#10, Kept);
end;

end.
