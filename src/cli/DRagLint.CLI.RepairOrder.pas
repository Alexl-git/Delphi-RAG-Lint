unit DRagLint.CLI.RepairOrder;

{ drag-lint 2.8 -- lane RISK28: the `--repair-order` report of the `metrics` verb. DRagLint.CLI.Metrics reads the flags; this unit
  runs the report (DRagLint.Report.RepairOrder) and writes it as text, JSON or a page. }

interface

const
  /// <summary>The entries per list without --top.</summary>
  REPAIR_ORDER_TOP = 10;
  /// <summary>The second usage line of `metrics`.</summary>
  REPAIR_ORDER_USAGE = 'drag-lint metrics --repair-order --db <file.sqlite> [--findings <lint-all.json>] [--in <path prefix>] [--top <n>] ' +
    '[--since <rev|YYYY-MM-DD>] [--coverage-db <idx>] [--config <file>] [--json | --html] [--output <file>]';

type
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
    /// <summary>The output file; '' = stdout.</summary>
    OutFile: string;
    /// <summary>Entries per list; 0 = all.</summary>
    Top: Integer;
    AsJson: Boolean;
    AsHtml: Boolean;
  end;

/// <summary>Builds the report and writes it.</summary>
/// <param name="pArgs">The run; AsJson and AsHtml exclude each other, neither = text.</param>
/// <returns>0 = written; 1 = the output file cannot be written; 2 = refused, with the reason on stderr: an index, a config, a findings
/// document or a start of the history that cannot be used.</returns>
/// <remarks>Read-only on the index and the repository.</remarks>
function RunRepairOrder(const pArgs: TRepairOrderArgs): Integer;

implementation

uses
  System.SysUtils, System.Classes, System.IOUtils, DRagLint.Query.Metrics, DRagLint.Report.RepairOrder, DRagLint.Report.RepairOrderText,
  DRagLint.Report.RepairOrderHtml;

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

{ '' when every file named on the command line is there. }
function MissingFile(const pArgs: TRepairOrderArgs): string;
begin
  Result:= '';
  for var Path in [pArgs.DbPath, pArgs.FindingsPath, pArgs.TestDb, pArgs.ConfigPath] do
    if (Path <> '') and not FileExists(Path) then
      Exit(Path + ' (no such file)');
end;

function RunRepairOrder(const pArgs: TRepairOrderArgs): Integer;
begin
  var Missing:= MissingFile(pArgs);
  if Missing <> '' then
    Exit(Refused(Missing, EXIT_REFUSED));
  var Options:= Default(TRepairOptions);
  Options.DbPath:= ExpandFileName(pArgs.DbPath);
  Options.FindingsPath:= pArgs.FindingsPath;
  Options.PathPrefix:= pArgs.PathPrefix;
  Options.Since:= pArgs.Since;
  Options.TestDb:= pArgs.TestDb;
  Options.ConfigPath:= pArgs.ConfigPath;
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
  if pArgs.OutFile = '' then
  begin
    Write(Text);
    Exit(EXIT_OK);
  end;
  try
    TFile.WriteAllBytes(pArgs.OutFile, TEncoding.UTF8.GetBytes(Text));
  except
    on E: EStreamError do
      Exit(Refused(E.Message, EXIT_NOT_WRITTEN));
    on E: EInOutError do
      Exit(Refused(E.Message, EXIT_NOT_WRITTEN));
  end;
  Writeln(Format('repair order: %d unit(s) and %d routine(s) with findings -> %s', [Length(Report.Units), Length(Report.Routines), pArgs.OutFile]));
  Result:= EXIT_OK;
end;

end.
