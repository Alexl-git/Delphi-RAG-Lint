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
    DRagLint.Core.CmdArgs, System.SysUtils
  , System.IOUtils
  , FireDAC.Comp.Client
  , DRagLint.Storage.FileMembership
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

{ The shared reader open (ConnectReadOnly) for a report that records nothing and for --trend; the shared writer open (ConnectWriter)
  only for the run that stores its row. NOT a bare OpenMode=ReadOnly: FireDAC's default `journal_mode = DELETE` on a read-only handle
  of a WAL index answers "disk I/O error" when its -shm is not there (a copied index); ConnectReadOnly names the header's journal
  mode (or opens a ReadOnly-attribute index immutable), so it reads a WAL index with no -shm and no -wal beside it. }
function OpenIndex(const pDb: string; pWrite: Boolean): TFDConnection;
begin
  Result:= TFDConnection.Create(nil);
  try
    if pWrite then ConnectWriter(Result, pDb) else ConnectReadOnly(Result, pDb);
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
    Conn:= OpenIndex(pArgs.DbPath, {pWrite=}False);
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
  Conn:= OpenIndex(pArgs.DbPath, not NoRecord);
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
