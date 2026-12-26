unit DRagLint.CLI.CoverageVerb;

{ The `coverage` verb: how much of the code the imported coverage report ran, per unit or per routine; with
  --changed-since only the lines changed since a revision (coverage of NEW code); with --fail-under a gate (exit 1).
  It reads the sidecar import-coverage wrote beside the index; it runs no test and writes nothing. }

interface

/// <summary>Runs the `coverage` verb from the process command line (ParamStr(2) onwards).</summary>
/// <returns>0 = answered, or the gate passed, or no changed line can run ("nothing to cover"); 1 = --fail-under and the
/// coverage is under the limit; 2 = usage error or refusal (no --db, no imported coverage, no line data, an unknown
/// revision or no working copy, a changed file whose coverage is older than its source); 3 = an unknown flag.</returns>
/// <remarks>
/// Read-only. Line data comes from `import-coverage` of a report written with -xml -xmllines; without it the verb refuses with
/// the reason and never guesses from the per-routine ratios (--by routine without --changed-since reads those ratios by design).
/// The working copy for --changed-since is the one that holds the folder of the index file. A line counts as covered when the
/// report says it ran; lines the report does not count (comments, declarations) are in neither number.
/// </remarks>
function RunCoverageGateVerb: Integer;

implementation

uses
  DRagLint.Core.CmdArgs, System.SysUtils, System.JSON, System.Generics.Collections, System.Generics.Defaults, System.Math,
  DRagLint.Core.CliError, // dl:unit DRagLint.Core.CliError accepted -- the verb reports an unknown flag with the shared cli_err_unknown_flag text every verb uses; the other CliError consts are other verbs' errors
  DRagLint.Query.Metrics,
  DRagLint.Query.Vcs,
  DRagLint.CLI.Coverage;

const
  CVerb = 'coverage';
  CExitOk = 0;
  CExitGate = 1;
  CExitUsage = 2;
  CExitUnknownFlag = 3;
  CFirstArg = 2; { ParamStr(1) is the verb }
  CPercent = 100;
  CAnyLine = High(Integer);
  CUsageLine = 'usage: drag-lint coverage --db <file.sqlite> [--by unit|routine] [--under <pct>] [--changed-since <rev>] [--fail-under <pct>] [--json]';
  CNoSidecar = 'no coverage imported for this index: run drag-lint import-coverage --in <report.xml> --db <file.sqlite> first';
  CNoLineData = 'no line data: write the report with -xml -xmllines (DelphiCodeCoverage), or use a Cobertura report with line rows, and import it again';
  CNothing = 'nothing to cover: no changed line can run';
  CSourceExt: array[0..2] of string = ('.pas', '.dpr', '.dpk');

type
  TCoverageVerbFlag = (vfDb, vfBy, vfUnder, vfChangedSince, vfFailUnder, vfJson, vfHelp, vfOutputEncoding);

const
  /// <summary>The spelling of each flag; the docs-sync guard reads this table.</summary>
  VERB_FLAG_NAMES: array[TCoverageVerbFlag] of string = ('--db', '--by', '--under', '--changed-since', '--fail-under', '--json', '--help', '--output-encoding');
  VERB_VALUE_FLAGS = [vfDb, vfBy, vfUnder, vfChangedSince, vfFailUnder, vfOutputEncoding];

type
  TVerbOptions = record
    DbPath: string;
    ByRoutine: Boolean;
    Under: Double;
    HasUnder: Boolean;
    ChangedSince: string;
    FailUnder: Double;
    HasFailUnder: Boolean;
    AsJson: Boolean;
    ShowHelp: Boolean;
  end;

  TCoverageItem = record
    Name: string;
    Covered: Integer;
    Counted: Integer;
  end;

function Usage(const pWhy: string): Integer;
begin
  Writeln(ErrOutput, 'ERROR: ' + CVerb + ': ' + pWhy);
  Writeln(ErrOutput, CUsageLine);
  Result:= CExitUsage;
end;

function BaseKey(const pPath: string): string;
begin
  Result:= ExtractFileName(pPath.Replace('/', '\')).ToLowerInvariant;
end;

function ParsePercent(const pText: string; out pValue: Double): Boolean;
begin
  var Fmt:= TFormatSettings.Invariant;
  Result:= TryStrToFloat(pText, pValue, Fmt) and (pValue >= 0) and (pValue <= CPercent);
end;

function ParseArgs(const pArgs: TArray<string>; out pOpts: TVerbOptions; out pError, pBadFlag: string): Boolean; // dl:ok duplicate-code@fa1c -- REVIEWED 2026-12-20 N24: the per-verb argument loop of import-coverage over this verb's own flag enum (the pattern every verb here follows); a shared loop would couple two verbs' flag tables
begin
  pOpts:= Default(TVerbOptions);
  pError:= '';
  pBadFlag:= '';
  var I:= 0;
  while I <= High(pArgs) do
  begin
    var Tok:= pArgs[I];
    var Flag:= vfDb;
    var Known:= False;
    for var F:= Low(TCoverageVerbFlag) to High(TCoverageVerbFlag) do
      if Tok = VERB_FLAG_NAMES[F] then
      begin
        Flag:= F;
        Known:= True;
      end;
    if (not Known) and ((Tok = '-h') or (Tok = '/?')) then
    begin
      Flag:= vfHelp;
      Known:= True;
    end;
    if not Known then
    begin
      pBadFlag:= Tok;
      pError:= 'Unknown argument: ' + Tok;
      Exit(False);
    end;
    var Value:= '';
    if Flag in VERB_VALUE_FLAGS then
    begin
      if (I + 1 > High(pArgs)) or pArgs[I + 1].StartsWith('--') then
      begin
        pError:= Tok + ' needs a value';
        Exit(False);
      end;
      Inc(I);
      Value:= pArgs[I];
    end;
    case Flag of
      vfDb: pOpts.DbPath:= ExpandFileName(Value);
      vfBy:
        if SameText(Value, 'unit') then
          pOpts.ByRoutine:= False
        else if SameText(Value, 'routine') then
          pOpts.ByRoutine:= True
        else
        begin
          pError:= '--by is unit or routine, not ' + Value;
          Exit(False);
        end;
      vfUnder:
        begin
          pOpts.HasUnder:= True;
          if not ParsePercent(Value, pOpts.Under) then
          begin
            pError:= '--under needs a percentage from 0 to 100, not ' + Value;
            Exit(False);
          end;
        end;
      vfFailUnder:
        begin
          pOpts.HasFailUnder:= True;
          if not ParsePercent(Value, pOpts.FailUnder) then
          begin
            pError:= '--fail-under needs a percentage from 0 to 100, not ' + Value;
            Exit(False);
          end;
        end;
      vfChangedSince: pOpts.ChangedSince:= Value;
      vfJson: pOpts.AsJson:= True;
      vfHelp: pOpts.ShowHelp:= True;
      vfOutputEncoding: ; { consumed before the dispatch; accepted so it is not "unknown" }
    end;
    Inc(I);
  end;
  Result:= True;
end;

function PercentOf(pCovered, pCounted: Integer): Double;
begin
  Result:= if pCounted = 0 then 0 else pCovered * CPercent / pCounted;
end;

{ True when covered/counted is under the limit; integer-exact at the limit (3 of 4 is not under 75). }
function IsUnder(pCovered, pCounted: Integer; pLimit: Double): Boolean;
begin
  Result:= pCovered * CPercent < pLimit * pCounted;
end;

{ The first indexed source path whose base name is the report file's, or ''. }
function IndexedPathOf(const pFileName: string; const pUnits: TArray<TMetricRow>; out pUnitName: string): string;
begin
  Result:= '';
  pUnitName:= pFileName;
  for var U in pUnits do
    if BaseKey(U.FilePath) = BaseKey(pFileName) then
    begin
      pUnitName:= U.Name;
      Exit(U.FilePath);
    end;
end;

function IsSourceFile(const pPath: string): Boolean;
begin
  Result:= False;
  for var Ext in CSourceExt do
    if SameText(ExtractFileExt(pPath), Ext) then
      Exit(True);
end;

{ Per unit: the lines of the report that ran / that count; pChanged <> nil keeps only the changed lines. }
function UnitItems(const pData: TCoverageData; const pUnits: TArray<TMetricRow>; const pChanged: IVcsChangedLines;
  out pNoCoverage: TArray<string>): TArray<TCoverageItem>;
begin
  Result:= [];
  pNoCoverage:= [];
  for var F in pData.Files do
  begin
    var Item:= Default(TCoverageItem);
    var Path:= IndexedPathOf(F.FileName, pUnits, Item.Name);
    for var R in F.Ranges do
      for var Line:= R.First to R.Last do
        if (pChanged = nil) or ((Path <> '') and pChanged.IsChanged(Path, Line, Line)) then
        begin
          Inc(Item.Counted);
          if R.Covered then
            Inc(Item.Covered);
        end;
    if Item.Counted > 0 then
      Result:= Result + [Item];
  end;
  if pChanged <> nil then
    for var C in pChanged.Files do
      if IsSourceFile(C.Path) then
      begin
        var Seen:= False;
        for var F in pData.Files do
          if BaseKey(F.FileName) = BaseKey(C.Path) then
            Seen:= True;
        if not Seen then
          pNoCoverage:= pNoCoverage + [C.Path];
      end;
  TArray.Sort<TCoverageItem>(Result, TComparer<TCoverageItem>.Construct(
    function(const pA, pB: TCoverageItem): Integer
    begin
      Result:= CompareText(pA.Name, pB.Name);
    end));
end;

{ Per routine, from the per-routine ratios of the report (no line spans in the index, so never narrowed to changed lines). }
function RoutineItems(const pData: TCoverageData; const pReport: TMetricsReport): TArray<TCoverageItem>;
begin
  Result:= [];
  var Files: TArray<string>:= [];
  for var U in pReport.Units do
    Files:= Files + [U.FilePath];
  var Match:= MatchCoverage(pReport.Routines, Files, pData);
  for var R in Match.Routines do
    if R.HasData and (R.Total > 0) then
    begin
      var Item:= Default(TCoverageItem);
      Item.Name:= R.Row.Name;
      Item.Covered:= R.Covered;
      Item.Counted:= R.Total;
      Result:= Result + [Item];
    end;
end;

{ The changed files whose coverage is older than their source: their line numbers no longer match, so the answer is refused. }
function StaleChangedFiles(const pData: TCoverageData; const pUnits: TArray<TMetricRow>; const pChanged: IVcsChangedLines): TArray<string>;
begin
  Result:= [];
  var Paths: TArray<string>:= [];
  for var U in pUnits do
    Paths:= Paths + [U.FilePath];
  for var Name in StaleCoverageFiles(pData, Paths) do
  begin
    var Unused: string;
    var Path:= IndexedPathOf(Name, pUnits, Unused);
    if (Path <> '') and pChanged.IsChanged(Path, 1, CAnyLine) then
      Result:= Result + [Name];
  end;
end;

function ListJson(const pItems: TArray<string>): TJSONArray;
begin
  Result:= TJSONArray.Create;
  for var S in pItems do
    Result.Add(S);
end;

function PercentText(pCovered, pCounted: Integer): string;
begin
  Result:= Format('%.1f%%', [PercentOf(pCovered, pCounted)], TFormatSettings.Invariant);
end;

procedure WriteAnswer(const pOpts: TVerbOptions; const pItems: TArray<TCoverageItem>; pCovered, pCounted: Integer;
  pPassed: Boolean; const pNoCoverage: TArray<string>);
begin
  var Nothing:= pCounted = 0;
  if pOpts.AsJson then
  begin
    var O:= TJSONObject.Create;
    try
      O.AddPair('by', if pOpts.ByRoutine then 'routine' else 'unit');
      if pOpts.ChangedSince <> '' then
        O.AddPair('changed_since', pOpts.ChangedSince);
      var Arr:= TJSONArray.Create;
      for var I in pItems do
      begin
        var Row:= TJSONObject.Create;
        Row.AddPair('name', I.Name);
        Row.AddPair('covered', TJSONNumber.Create(I.Covered));
        Row.AddPair('counted', TJSONNumber.Create(I.Counted));
        Row.AddPair('percent', TJSONNumber.Create(RoundTo(PercentOf(I.Covered, I.Counted), -1)));
        Arr.AddElement(Row);
      end;
      O.AddPair('items', Arr);
      O.AddPair('covered', TJSONNumber.Create(pCovered));
      O.AddPair('counted', TJSONNumber.Create(pCounted));
      O.AddPair('percent', TJSONNumber.Create(RoundTo(PercentOf(pCovered, pCounted), -1)));
      O.AddPair('nothing_to_cover', TJSONBool.Create(Nothing));
      if pOpts.HasFailUnder then
      begin
        O.AddPair('fail_under', TJSONNumber.Create(pOpts.FailUnder));
        O.AddPair('passed', TJSONBool.Create(pPassed));
      end;
      O.AddPair('changed_files_without_coverage', ListJson(pNoCoverage));
      Writeln(O.ToJSON);
    finally
      O.Free;
    end;
    Exit;
  end;
  if Nothing then
    Writeln(CNothing)
  else
  begin
    for var I in pItems do
      Writeln(Format('  %-48s %5d of %5d  %s', [I.Name, I.Covered, I.Counted, PercentText(I.Covered, I.Counted)]));
    Writeln(Format('total: %d of %d line(s) ran, %s%s', [pCovered, pCounted, PercentText(pCovered, pCounted),
      if pOpts.ChangedSince <> '' then ' (changed since ' + pOpts.ChangedSince + ')' else '']));
  end;
  for var P in pNoCoverage do
    Writeln('  changed file without coverage data: ' + P);
  if pOpts.HasFailUnder and not Nothing then
    Writeln(if pPassed then Format('gate passed: %s >= %s', [PercentText(pCovered, pCounted), FloatToStr(pOpts.FailUnder, TFormatSettings.Invariant) + '%'])
      else Format('gate FAILED: %s is under %s', [PercentText(pCovered, pCounted), FloatToStr(pOpts.FailUnder, TFormatSettings.Invariant) + '%']));
end;

{ Narrows the run to the lines changed since the revision. False = refused (pWhy says why). }
function ReadChanged(const pOpts: TVerbOptions; out pChanged: IVcsChangedLines; out pWhy: string): Boolean;
begin
  pChanged:= nil;
  var Copy: TVcsWorkingCopy;
  Result:= FindWorkingCopy(ExtractFilePath(pOpts.DbPath), Copy, pWhy) and ChangedLinesSince(Copy, pOpts.ChangedSince, pChanged, pWhy);
end;

{ Reads the sidecar, the index and the changed lines; '' when all is in hand, else the reason to refuse. }
function Gather(const pOpts: TVerbOptions; out pData: TCoverageData; out pReport: TMetricsReport; out pChanged: IVcsChangedLines): string;
begin
  Result:= '';
  pChanged:= nil;
  pData:= Default(TCoverageData);
  pReport:= Default(TMetricsReport);
  if not LoadCoverageSidecar(pOpts.DbPath, pData) then
    Result:= CNoSidecar;
  if Result = '' then
    try
      pReport:= LoadMetrics(pOpts.DbPath, DefaultMetricsOptions);
    except
      on E: EMetricsError do
        Result:= E.Message;
    end;
  if (Result = '') and pOpts.ByRoutine and (pOpts.ChangedSince <> '') then
    Result:= '--by routine cannot be narrowed with --changed-since: the index holds no routine end line';
  if (Result = '') and (Length(pData.Files) = 0) and not (pOpts.ByRoutine and (pOpts.ChangedSince = '')) then
    Result:= CNoLineData;
  if (Result = '') and (pOpts.ChangedSince <> '') and not ReadChanged(pOpts, pChanged, Result) then
    Exit;
  if (Result = '') and (pChanged <> nil) and not pOpts.ByRoutine then
  begin
    var Stale:= StaleChangedFiles(pData, pReport.Units, pChanged);
    if Length(Stale) > 0 then
      Result:= 'coverage older than the source: ' + string.Join(', ', Stale) + '; run the tests and import-coverage again';
  end;
end;

function Execute(const pOpts: TVerbOptions): Integer;
begin
  var Data: TCoverageData;
  var Report: TMetricsReport;
  var Changed: IVcsChangedLines;
  var Why:= Gather(pOpts, Data, Report, Changed);
  if Why <> '' then
    Exit(Usage(Why));
  var NoCoverage: TArray<string>:= [];
  var Items:= if pOpts.ByRoutine then RoutineItems(Data, Report) else UnitItems(Data, Report.Units, Changed, NoCoverage);
  var Covered:= 0;
  var Counted:= 0;
  for var I in Items do
  begin
    Inc(Covered, I.Covered);
    Inc(Counted, I.Counted);
  end;
  if pOpts.HasUnder then
  begin
    var Kept: TArray<TCoverageItem>:= [];
    for var I in Items do
      if IsUnder(I.Covered, I.Counted, pOpts.Under) then
        Kept:= Kept + [I];
    Items:= Kept;
  end;
  var Passed:= (Counted = 0) or not (pOpts.HasFailUnder and IsUnder(Covered, Counted, pOpts.FailUnder));
  WriteAnswer(pOpts, Items, Covered, Counted, Passed, NoCoverage);
  Result:= if Passed then CExitOk else CExitGate;
end;

function RunCoverageGateVerb: Integer;
begin
  var Args: TArray<string>:= [];
  for var I:= CFirstArg to ParamCount do
    Args:= Args + [ParamStr(I)];
  var Opts: TVerbOptions;
  var Err, Bad: string;
  if not ParseArgs(Args, Opts, Err, Bad) then
  begin
    if Bad <> '' then
    begin
      WriteCliError(CLI_ERR_UNKNOWN_FLAG, Err, CommandLineWantsJson, 'flag', Bad);
      Result:= CExitUnknownFlag;
    end
    else
      Result:= Usage(Err);
  end
  else if Opts.ShowHelp then
  begin
    Writeln(CUsageLine);
    Result:= CExitOk;
  end
  else if Opts.DbPath = '' then
    Result:= Usage('give --db <file.sqlite>')
  else
    Result:= Execute(Opts);
end;

end.
