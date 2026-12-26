unit DRagLint.CLI.RepairOrder;

{ drag-lint 2.8 -- lane RISK28: the `--repair-order` report of the `metrics` verb. DRagLint.CLI.Metrics reads the flags; this unit
  runs the report (DRagLint.Report.RepairOrder) and writes it as text, JSON or a page. }

interface

const
  /// <summary>The entries per list without --top.</summary>
  REPAIR_ORDER_TOP = 10;
  /// <summary>The second usage line of `metrics`.</summary>
  REPAIR_ORDER_USAGE = 'drag-lint metrics --repair-order --db <file.sqlite> [--findings <lint-all.json>] [--in <path prefix>] [--top <n>] ' +
    '[--sort <column>] [--since <rev|YYYY-MM-DD>] [--coverage-db <idx>] [--config <file>] [--json | --html] [--output <file>]';

type
  /// <summary>Finds the lint config that belongs to an index; '' when there is none.</summary>
  TConfigOfIndex = function(const pDbPath: string): string;

  /// <summary>One run of the report.</summary>
  TRepairOrderArgs = record
    /// <summary>The index.</summary>
    DbPath: string;
    /// <summary>A lint-all --json document; '' = run lint-all.</summary>
    FindingsPath: string;
    /// <summary>Only files under this path; '' = all.</summary>
    PathPrefix: string;
    /// <summary>The start of the history; '' = all of it.</summary>
    Since: string;
    /// <summary>The index with the tests or the coverage; '' = DbPath.</summary>
    TestDb: string;
    /// <summary>The config with the weights; '' = the one of the project.</summary>
    ConfigPath: string;
    /// <summary>Asked for the config of the project when ConfigPath is ''; nil = built-in weights.</summary>
    ConfigOfIndex: TConfigOfIndex;
    /// <summary>The output file; '' = stdout.</summary>
    OutFile: string;
    /// <summary>The column that decides the places, one of SORT_NAMES; '' = priority.</summary>
    Sort: string;
    /// <summary>Entries per list; 0 = all.</summary>
    Top: Integer;
    AsJson: Boolean;
    AsHtml: Boolean;
  end;

/// <summary>Builds the report and writes it.</summary>
/// <param name="pArgs">The run; AsJson and AsHtml exclude each other, neither = text.</param>
/// <returns>0 = written; 1 = the output file cannot be written; 2 = refused, with the reason on stderr: an index, a config, a findings
/// document, a sort column or a start of the history that cannot be used.</returns>
/// <remarks>Without FindingsPath it says on stderr that a complete lint-all runs first and how to reuse a saved one, and passes the
/// progress lines of that run on. Read-only on the index and the repository; keeps what it read of the history in a file beside the index.</remarks>
function RunRepairOrder(const pArgs: TRepairOrderArgs): Integer;

implementation

uses
  DRagLint.Core.DirWalk,
  System.SysUtils, System.Classes, System.IOUtils, DRagLint.Query.Metrics, DRagLint.Report.RepairOrderText, DRagLint.Report.RepairOrderHtml,
  DRagLint.Report.RepairOrder; // dl:unit DRagLint.Report.RepairOrder accepted -- sort_names is the list --sort accepts; it stands beside the type it names

const
  EXIT_OK = 0;
  EXIT_NOT_WRITTEN = 1;
  EXIT_REFUSED = 2;

function Refused(const pWhy: string; pExitCode: Integer): Integer;
begin
  Writeln(ErrOutput, 'ERROR: metrics --repair-order: ' + pWhy);
  Flush(ErrOutput);
  Result:= pExitCode;
end;

procedure Say(pLine: string);
begin
  Writeln(ErrOutput, pLine);
  Flush(ErrOutput);
end;

{ '' when the sort column exists and every file named on the command line is there. }
function ArgumentProblem(const pArgs: TRepairOrderArgs; out pSort: TRepairSort): string;
begin
  Result:= '';
  pSort:= rsPriority;
  while (pArgs.Sort <> '') and not SameText(pArgs.Sort, SORT_NAMES[pSort]) do
  begin
    if pSort = High(TRepairSort) then
      Exit('--sort ' + pArgs.Sort + ' (choose ' + string.Join(', ', SORT_NAMES) + ')');
    Inc(pSort);
  end;
  for var Path in [pArgs.DbPath, pArgs.FindingsPath, pArgs.TestDb, pArgs.ConfigPath] do
    if (Path <> '') and not FileExists(Path) then
      Exit(Path + ' (no such file)');
end;

{ Writes the document to a file and says so on stdout. }
function WriteDocument(const pText, pFile: string; const pReport: TRepairReport): Integer;
begin
  Result:= EXIT_OK;
  try
    CreateFolderOf(pFile);
    TFile.WriteAllBytes(pFile, TEncoding.UTF8.GetBytes(pText));
    Writeln(Format('repair order: %d unit(s) and %d routine(s) with findings -> %s', [Length(pReport.Units), Length(pReport.Routines), pFile]));
  except
    on E: EStreamError do
      Result:= Refused(E.Message, EXIT_NOT_WRITTEN);
    on E: EInOutError do
      Result:= Refused(E.Message, EXIT_NOT_WRITTEN);
  end;
end;

function RunRepairOrder(const pArgs: TRepairOrderArgs): Integer;
begin
  var Options:= Default(TRepairOptions);
  var Problem:= ArgumentProblem(pArgs, Options.Sort);
  if Problem <> '' then
    Exit(Refused(Problem, EXIT_REFUSED));
  Options.DbPath:= ExpandFileName(pArgs.DbPath);
  Options.FindingsPath:= pArgs.FindingsPath;
  Options.PathPrefix:= pArgs.PathPrefix;
  Options.Since:= pArgs.Since;
  Options.TestDb:= pArgs.TestDb;
  Options.ConfigPath:= pArgs.ConfigPath;
  if (pArgs.ConfigPath = '') and Assigned(pArgs.ConfigOfIndex) then
    Options.ProjectConfig:= pArgs.ConfigOfIndex(Options.DbPath);
  if pArgs.FindingsPath = '' then
  begin
    Say(Format('metrics --repair-order: no --findings file, so a complete lint-all runs first; on a large project that takes minutes.'#13#10 +
      '  To reuse one run: drag-lint lint-all --db "%s" --json > findings.json, then add --findings findings.json', [Options.DbPath]));
    Options.OnProgress:= Say;
  end;
  var Report: TRepairReport;
  try
    Report:= BuildRepairOrder(Options);
  except
    on E: ERepairOrder do
      Exit(Refused(E.Message, EXIT_REFUSED));
    on E: EMetricsError do
      Exit(Refused(E.Message, EXIT_REFUSED));
  end;
  var Text:= if pArgs.AsJson then RepairOrderJson(Report, pArgs.Top) else if pArgs.AsHtml then RepairOrderHtml(Report, pArgs.Top)
    else RepairOrderText(Report, pArgs.Top);
  Result:= EXIT_OK;
  if pArgs.OutFile = '' then
    Write(Text)
  else
    Result:= WriteDocument(Text, pArgs.OutFile, Report);
end;

end.
