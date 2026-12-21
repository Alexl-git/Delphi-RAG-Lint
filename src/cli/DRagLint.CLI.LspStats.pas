unit DRagLint.CLI.LspStats;

{ 2.2 LSPSTATS: the `lsp-stats` verb -- the deterministic DL-versus-DelphiLSP disagreement report (gaps by site kind,
  conflicts, per-version trend). Reads the index and its typefacts sidecar; no DelphiLSP, no model. The run stores its
  counts in the index DB (table lsp_stats_trend) unless --no-record; --trend only reads that table.
  Exit: 0 report written (a report with disagreements is still exit 0); 2 NOT CHECKED (no DB, no sidecar, bad flag). }

interface

uses
    DRagLint.CLI.Common
  ;

/// <summary>CLI entry of `lsp-stats`: reads the verb's own flags from ParamStr.</summary>
/// <param name="pArgs">The parsed common arguments (DbPath, AsJson, Limit).</param>
/// <returns>0 report or trend written; 2 NOT CHECKED (usage error, no sidecar, DB not openable).</returns>
function RunLspStatsVerb(const pArgs: TArgs): Integer;

implementation

uses
    System.SysUtils
  , System.IOUtils
  , FireDAC.Comp.Client
  , DRagLint.Core.Model // dl:unit DRagLint.Core.Model accepted -- DRAGLINT_VERSION labels the trend row
  , DRagLint.Index.LspStats
  , DRagLint.LSP.TypeFactsStore
  ;

function FlagValue(const pFlag: string; out pValue: string): Boolean;
begin
  Result:= False;
  pValue:= '';
  for var I: Integer:= 1 to ParamCount - 1 do
    if ParamStr(I) = pFlag then
    begin
      pValue:= ParamStr(I + 1);
      Exit(True);
    end;
end;

function Fail(const pMsg: string): Integer;
begin
  Writeln(ErrOutput, 'lsp-stats: NOT CHECKED: ', pMsg);
  Result:= 2;
end;

{ ReadWrite even for the read-only paths: a ReadOnly SQLite connection to a WAL index without its -shm answers "disk I/O error" (cf. Lint.ProjectChecks). }
function OpenIndex(const pDb: string): TFDConnection;
begin
  Result:= TFDConnection.Create(nil);
  try
    Result.Params.Values['DriverID']:= 'SQLite';
    Result.Params.Values['Database']:= pDb;
    Result.Params.Values['OpenMode']:= 'ReadWrite';
    Result.Params.Values['LockingMode']:= 'Normal';
    Result.Params.Values['StringFormat']:= 'Unicode';
    Result.Connected:= True;
  except
    Result.Free;
    raise;
  end;
end;

const
  DEFAULT_EXAMPLES = 3;

function RunLspStatsVerb(const pArgs: TArgs): Integer;
var
  Conn   : TFDConnection;
  Report : TLspStatsReport;
  Facts  : string;
  Version: string;
  Text   : string;
  Examples: Integer;
  Recorded: Boolean;
begin
  if not TFile.Exists(pArgs.DbPath) then Exit(Fail('the index DB does not exist: ' + pArgs.DbPath));
  var Project: string:= TPath.GetFileNameWithoutExtension(pArgs.DbPath);
  var AsJson: Boolean:= pArgs.AsJson or SameText(pArgs.Format, 'json');
  if not FlagValue('--facts', Facts) then Facts:= TypeFactsPathFor(pArgs.DbPath);
  if not FlagValue('--dl-version', Version) then Version:= DRAGLINT_VERSION;
  Examples:= DEFAULT_EXAMPLES;
  if FlagValue('--examples', Text) and (not TryStrToInt(Text, Examples) or (Examples < 1)) then
    Exit(Fail('--examples must be a whole number of at least 1, got: ' + Text));
  var NoRecord: Boolean:= pArgs.LspStatsNoRecord;
  Recorded:= False;
  if pArgs.LspStatsTrend then
  begin
    Conn:= OpenIndex(pArgs.DbPath);
    try
      var Rows: TArray<TLspTrendRow>:= ReadLspTrend(Conn, Project);
      Write(if AsJson then LspTrendJson(Project, Rows) + #13#10 else LspTrendText(Project, Rows));
    finally
      Conn.Free;
    end;
    Exit(0);
  end;
  if not TFile.Exists(Facts) then
    Exit(Fail('no typefacts sidecar at ' + Facts + ' (run `typefacts` first)'));
  Conn:= OpenIndex(pArgs.DbPath);
  try
    try
      BuildLspStats(Conn, Facts, Examples, if pArgs.LimitGiven then pArgs.Limit else 0, pArgs.LibraryDbs, Report);
    except
      on E: ETypeFactsStore do Exit(Fail(E.Message));
    end;
    if not NoRecord then
      try
        RecordLspStats(Conn, Project, Version, Report);
        Recorded:= True;
      except
        on E: Exception do Writeln(ErrOutput, 'lsp-stats: WARNING: trend not recorded: ', E.Message);
      end;
  finally
    Conn.Free;
  end;
  Write(if AsJson then LspStatsJson(Report, Project, Version, Recorded) + #13#10 else LspStatsText(Report));
  Result:= 0;
end;

end.
