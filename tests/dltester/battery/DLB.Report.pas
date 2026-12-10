unit DLB.Report;

/// <summary>The battery's outputs in the shapes the COLLECTOR step reads: console lines,
/// &lt;log-dir&gt;\results.csv and the shared results.tsv.</summary>
/// <remarks>DESIGN.txt section 6. results.csv is byte-compatible with run_battery.ps1's
/// `Export-Csv -Encoding utf8` (pwsh 7): header "Runner","State","ExitCode","Seconds","Log","Budget",
/// every value quoted with "" escapes, a $null ExitCode written as an EMPTY UNQUOTED field, CRLF, no
/// BOM, Seconds = Math.Round(x, 1) printed as .NET prints a double ("12", "12.3").</remarks>

interface

uses
  System.Generics.Collections,
  DLB.Discover;

type
  /// <summary>Output helpers; stateless.</summary>
  TDLBReport = class
  public
    /// <summary>Writes one console line and flushes (battery.out is read while the run is live).</summary>
    /// <param name="pLine">Text.</param>
    class procedure Say(const pLine: string);
    /// <summary>Writes text without a line end and flushes.</summary>
    /// <param name="pText">Text.</param>
    class procedure SayNoNewline(const pText: string);
    /// <summary>The CSV Seconds value: banker's rounding to one decimal, invariant, no trailing ".0".</summary>
    /// <param name="pSeconds">Seconds.</param>
    /// <returns>e.g. '12', '12.3'.</returns>
    class function CsvSeconds(pSeconds: Double): string;
    /// <summary>The console {0:N1} value: one decimal with a thousands separator (en-US).</summary>
    /// <param name="pValue">Value.</param>
    /// <returns>e.g. '1,234.5'.</returns>
    class function N1(pValue: Double): string;
    /// <summary>Writes results.csv for pJobs in their list order.</summary>
    /// <param name="pPath">Target file.</param>
    /// <param name="pJobs">Jobs with results (a job without State is written as a dropped FAIL row).</param>
    class procedure WriteCsv(const pPath: string; pJobs: TList<TDLBJob>);
    /// <summary>Appends the RUN-START, one line per job and RUN-END to the shared results.tsv.</summary>
    /// <param name="pJobs">Jobs.</param>
    /// <param name="pStart">Run start (local time).</param>
    /// <param name="pMs">Wall-clock milliseconds.</param>
    /// <param name="pExit">The driver's exit code.</param>
    /// <param name="pCounts">pass, fail (FAIL + TIMEOUT), skip.</param>
    class procedure WriteTsv(pJobs: TList<TDLBJob>; pStart: TDateTime; pMs: Int64; pExit: Integer;
      const pCounts: array of Integer);
    /// <summary>A full-width banner (run_battery.ps1 Write-BatteryBanner).</summary>
    /// <param name="pTitle">Title line.</param>
    /// <param name="pLines">Body lines.</param>
    class procedure Banner(const pTitle: string; const pLines: array of string);
    /// <summary>The per-runner log name: the relative path with / and \ turned into __, plus .log.</summary>
    /// <param name="pRel">Relative path.</param>
    /// <returns>File name.</returns>
    class function LogName(const pRel: string): string;
  end;

const
  /// <summary>Text of a result row whose job never produced one.</summary>
  DLB_DROPPED_LOG = '(no result -- dropped by the parallel driver)';

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Math,
  System.IOUtils,
  DLT.Results;

const
  BANNER_WIDTH = 78;
  TENTHS = 10;
  MS_PER_SEC = 1000;
  IDX_PASS = 0;
  IDX_FAIL = 1;
  IDX_SKIP = 2;

var
  GInv: TFormatSettings;

class procedure TDLBReport.Say(const pLine: string);
begin
  Writeln(pLine);
  Flush(Output);
end;

class procedure TDLBReport.SayNoNewline(const pText: string);
begin
  Write(pText);
  Flush(Output);
end;

class function TDLBReport.CsvSeconds(pSeconds: Double): string;
begin
  { Delphi Round is banker's rounding, like Math.Round(x, 1) }
  Result:= FloatToStr(Round(pSeconds * TENTHS) / TENTHS, GInv);
end;

class function TDLBReport.N1(pValue: Double): string;
begin
  Result:= FormatFloat('#,##0.0', pValue, GInv);
end;

function CsvField(const pValue: string): string;
begin
  Result:= '"' + pValue.Replace('"', '""') + '"';
end;

class procedure TDLBReport.WriteCsv(const pPath: string; pJobs: TList<TDLBJob>);
begin
  var SB: TStringBuilder:= TStringBuilder.Create;
  try
    SB.Append('"Runner","State","ExitCode","Seconds","Log","Budget"'#13#10);
    for var J: TDLBJob in pJobs do
    begin
      var Exit_: string:= if J.ExitCode = '' then '' else CsvField(J.ExitCode);
      if J.State = '' then
        SB.Append(CsvField(J.Rel) + ',' + CsvField('FAIL') + ',,' + CsvField('0') + ',' + CsvField(DLB_DROPPED_LOG) + ','#13#10)
      else
        SB.Append(CsvField(J.Rel) + ',' + CsvField(J.State) + ',' + Exit_ + ',' + CsvField(CsvSeconds(J.Seconds)) + ',' +
          CsvField(J.LogFile) + ',' + CsvField(IntToStr(J.Budget)) + #13#10);
    end;
    TFile.WriteAllBytes(pPath, TEncoding.UTF8.GetBytes(SB.ToString)); { UTF-8 without a BOM, like pwsh 7 }
  finally
    SB.Free;
  end;
end;

class procedure TDLBReport.WriteTsv(pJobs: TList<TDLBJob>; pStart: TDateTime; pMs: Int64; pExit: Integer;
  const pCounts: array of Integer);
begin
  var Path: string:= GetEnvironmentVariable('DLTESTER_RESULTS');
  if Path = '' then
  begin
    var Base: string:= GetEnvironmentVariable('DLTESTER_TEMP');
    if Base = '' then Base:= TPath.Combine(TPath.GetTempPath, 'dltester');
    Path:= TPath.Combine(Base, 'results.tsv');
  end;
  var RunId: string:= Format('battery-%s-%d', [FormatDateTime('yyyymmdd-hhnnss', pStart), GetCurrentProcessId]);
  var W: TDLResultsWriter:= TDLResultsWriter.Create(Path, RunId, 'DLBattery.exe');
  try
    try
      W.RunStart(pJobs.Count);
      for var J: TDLBJob in pJobs do
      begin
        var Outcome: TDLOutcome:= doFail;
        if J.State = 'PASS' then Outcome:= doPass
        else if J.State = 'SKIP' then Outcome:= doSkip;
        var Area: string:= ExtractFileDir(J.Rel.Replace('/', '\'));
        if Area.StartsWith('tests\', True) then Area:= Area.Substring(Length('tests\'));
        if (Area = '') or SameText(Area, 'tests') then Area:= '-';
        var Msg: string:= '';
        if Outcome <> doPass then Msg:= Format('%s exit=%s log=%s', [J.State, J.ExitCode, J.LogFile]);
        W.TestLine(Area, J.Rel, Outcome, Round(J.Seconds * MS_PER_SEC), Msg);
      end;
      W.RunEnd(pJobs.Count, pCounts[IDX_PASS], pCounts[IDX_FAIL], pCounts[IDX_SKIP], pMs, pExit);
    except
      on E: Exception do Say('  (results.tsv not written: ' + E.Message + ')');
    end;
  finally
    W.Free;
  end;
end;

class procedure TDLBReport.Banner(const pTitle: string; const pLines: array of string);
begin
  var Bar: string:= StringOfChar('=', BANNER_WIDTH);
  Say('');
  Say(Bar);
  Say('  ' + pTitle);
  for var L: string in pLines do Say('  ' + L);
  Say(Bar);
  Say('');
end;

class function TDLBReport.LogName(const pRel: string): string;
begin
  Result:= pRel.Replace('\', '__').Replace('/', '__') + '.log';
end;

initialization
  GInv:= TFormatSettings.Invariant;

end.
