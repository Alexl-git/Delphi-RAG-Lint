unit DRagLint.CLI.MapReport;

{ drag-lint 1.69 -- lane MAPREPORT (gap G-49b): the `map-report` verb.
  `map-report --map <file.map>` prints the units a Delphi linker map links, biggest first, with the bytes each unit
  occupies (all its segments), its share of the image and its segment count. The reader is
  DRagLint.Report.MapFile.ReadLinkerMapSizes (the one `sbom --map` uses). Parses its own flags like `sbom`:
  DRagLint.CLI.ParseArgs returns before its flag loop for this verb. The accepted flags are in ONE table named
  MAP_REPORT_FLAG_NAMES, which the docs-sync guard (check 9) reads. Needs no index and no project. }

interface

type
  /// <summary>The flags `map-report` accepts.</summary>
  TMapReportFlag = (mrfMap, mrfTop, mrfJson, mrfHelp, mrfOutputEncoding);

const
  /// <summary>The spelling of each flag; tests\autotest\run_docs_sync_guard.ps1 reads this table as the verb's
  /// accepted-flag set: rename it there too.</summary>
  MAP_REPORT_FLAG_NAMES: array[TMapReportFlag] of string = ('--map', '--top', '--json', '--help', '--output-encoding');

/// <summary>Runs the `map-report` verb from the process command line (ParamStr(2) onwards).</summary>
/// <returns>0 = report written; 1 = the map is missing, is not a detailed linker map, or names no linked unit;
/// 2 = usage error (no --map, --top not a whole number >= 0); 3 = unknown flag.</returns>
/// <remarks>
/// Read-only: the map is never written and no index is opened. Text shows the --top biggest units (default 20,
/// 0 = all); --json is never cut: schema "map-report/1", map, total_bytes, unit_count, units[{unit, bytes,
/// segments}] biggest first (ties by name). Every error goes to stderr and leaves stdout empty.
/// </remarks>
function RunMapReportVerb: Integer;

implementation

uses
  DRagLint.Core.CmdArgs, DRagLint.Core.JsonFile, { JsonDocText }
  System.SysUtils
, System.JSON
, System.Math
, System.Generics.Collections
, System.Generics.Defaults
, DRagLint.Core.CliError // dl:unit DRagLint.Core.CliError accepted -- the verb reports an unknown flag with the shared cli_err_unknown_flag text every verb uses; the other CliError consts are other verbs' errors
, DRagLint.CLI.HelpText
, DRagLint.Report.MapFile
  ;

const
  VERB_NAME = 'map-report';
  EXIT_OK = 0;
  EXIT_MAP = 1;
  EXIT_USAGE = 2;
  EXIT_UNKNOWN_FLAG = 3;
  FIRST_ARG = 2; { ParamStr(1) is the verb }
  DEFAULT_TOP = 20;
  PERCENT = 100;
  JSON_INDENT = 2;
  USAGE_LINE = 'usage: drag-lint map-report --map <file.map> [--top N] [--json]';
  SCHEMA = 'map-report/1';

type
  { The parsed command line of one run. }
  TMapReportArgs = record
    MapPath: string;
    Top: Integer;
    AsJson: Boolean;
    ShowHelp: Boolean;
  end;

function Usage(const pWhy: string): Integer;
begin
  Writeln(ErrOutput, 'ERROR: ', VERB_NAME, ': ', pWhy);
  Writeln(ErrOutput, '       ', USAGE_LINE);
  Flush(ErrOutput);
  Result:= EXIT_USAGE;
end;

{ False with pError (and pBadFlag for an unknown flag) set. }
function ParseArgs(out pArgs: TMapReportArgs; out pError, pBadFlag: string): Boolean;
begin
  pArgs:= Default(TMapReportArgs);
  pArgs.Top:= DEFAULT_TOP;
  pError:= '';
  pBadFlag:= '';
  var I:= FIRST_ARG;
  while I <= ParamCount do
  begin
    var Tok:= ParamStr(I);
    var Known:= (Tok = '-h') or (Tok = '/?');
    var Flag:= mrfHelp;
    for var F:= Low(TMapReportFlag) to High(TMapReportFlag) do
      if Tok = MAP_REPORT_FLAG_NAMES[F] then
      begin
        Flag:= F;
        Known:= True;
      end;
    if not Known then
    begin
      pBadFlag:= Tok;
      pError:= 'Unknown argument: ' + Tok;
      Exit(False);
    end;
    var Value:= '';
    if Flag in [mrfMap, mrfTop, mrfOutputEncoding] then
    begin
      if (I + 1 > ParamCount) or ParamStr(I + 1).StartsWith('--') then
      begin
        pError:= Tok + ' needs a value';
        Exit(False);
      end;
      Inc(I);
      Value:= ParamStr(I);
    end;
    case Flag of
      mrfMap: pArgs.MapPath:= ExpandFileName(Value);
      mrfTop:
        if not (TryStrToInt(Value, pArgs.Top) and (pArgs.Top >= 0)) then
        begin
          pError:= '--top needs a whole number >= 0 (0 = all units)';
          Exit(False);
        end;
      mrfJson: pArgs.AsJson:= True;
      mrfHelp: pArgs.ShowHelp:= True;
      mrfOutputEncoding: ; { consumed by Run before the dispatch; accepted so it is not "unknown" }
    end;
    Inc(I);
  end;
  Result:= True;
end;

{ Biggest first; equal sizes by name, so the order is the same on every run. }
procedure SortBySize(var pSizes: TMapUnitSizes);
begin
  TArray.Sort<TMapUnitSize>(pSizes, TComparer<TMapUnitSize>.Construct(
    function(const pA, pB: TMapUnitSize): Integer
    begin
      Result:= CompareValue(pB.Bytes, pA.Bytes);
      if Result = 0 then
        Result:= CompareText(pA.UnitName, pB.UnitName);
    end));
end;

function TotalBytes(const pSizes: TMapUnitSizes): Int64;
begin
  Result:= 0;
  for var Row in pSizes do
    Inc(Result, Row.Bytes);
end;

procedure WriteJson(const pArgs: TMapReportArgs; const pSizes: TMapUnitSizes; pTotal: Int64);
begin
  var Root:= TJSONObject.Create;
  try
    Root.AddPair('schema', SCHEMA);
    Root.AddPair('map', pArgs.MapPath);
    Root.AddPair('total_bytes', TJSONNumber.Create(pTotal));
    Root.AddPair('unit_count', TJSONNumber.Create(Length(pSizes)));
    var Units:= TJSONArray.Create;
    Root.AddPair('units', Units);
    for var Row in pSizes do
    begin
      var One:= TJSONObject.Create;
      One.AddPair('unit', Row.UnitName);
      One.AddPair('bytes', TJSONNumber.Create(Row.Bytes));
      One.AddPair('segments', TJSONNumber.Create(Row.Segments));
      Units.AddElement(One);
    end;
    Writeln(JsonDocText(Root, JSON_INDENT));
  finally
    Root.Free;
  end;
end;

procedure WriteText(const pArgs: TMapReportArgs; const pSizes: TMapUnitSizes; pTotal: Int64);
begin
  var Shown:= Length(pSizes);
  if (pArgs.Top > 0) and (pArgs.Top < Shown) then
    Shown:= pArgs.Top;
  Writeln(Format('map-report: %s', [pArgs.MapPath]));
  Writeln(Format('units linked: %d   image bytes: %d', [Length(pSizes), pTotal]));
  Writeln(Format('%12s %7s %5s  %s', ['bytes', 'share', 'segs', 'unit']));
  for var I:= 0 to Shown - 1 do
    Writeln(Format('%12d %6.1f%% %5d  %s', [pSizes[I].Bytes, pSizes[I].Bytes * PERCENT / pTotal, pSizes[I].Segments,
      pSizes[I].UnitName], TFormatSettings.Invariant));
  if Shown < Length(pSizes) then
    Writeln(Format('(%d more unit(s); --top 0 shows all)', [Length(pSizes) - Shown]));
end;

function RunMapReportVerb: Integer;
var
  Args: TMapReportArgs;
  Sizes: TMapUnitSizes;
  Error, BadFlag: string;
begin
  if not ParseArgs(Args, Error, BadFlag) then
  begin
    if BadFlag = '' then Exit(Usage(Error));
    WriteCliError(CLI_ERR_UNKNOWN_FLAG, Error, CommandLineWantsJson, 'flag', BadFlag);
    Exit(EXIT_UNKNOWN_FLAG);
  end;
  if Args.ShowHelp then
  begin
    WriteVerbHelp(VERB_NAME);
    Exit(EXIT_OK);
  end;
  if Args.MapPath = '' then Exit(Usage('give --map <file.map>'));
  if not ReadLinkerMapSizes(Args.MapPath, Sizes, Error) then
  begin
    Writeln(ErrOutput, 'ERROR: ', VERB_NAME, ': ', Error);
    Flush(ErrOutput);
    Exit(EXIT_MAP);
  end;
  SortBySize(Sizes);
  var Total:= TotalBytes(Sizes);
  if Args.AsJson then WriteJson(Args, Sizes, Total)
  else WriteText(Args, Sizes, Total);
  Result:= EXIT_OK;
end;

end.
