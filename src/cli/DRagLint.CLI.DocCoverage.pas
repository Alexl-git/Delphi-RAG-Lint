unit DRagLint.CLI.DocCoverage;

{ The verb `doc-coverage`: the share of the public surface that has documentation of its own, per unit and in total, and a
  gate for the build: --baseline and --changed-since fail it for NEW declarations without documentation, --fail-under for a
  total under a limit. Reads the index (and git or hg for --changed-since); writes nothing but --write-baseline. }

interface

/// <summary>Runs `drag-lint doc-coverage`; the flags are read from the command line.</summary>
/// <returns>0 = written and every gate passed; 1 = a gate failed; 2 = usage, no index, no baseline, no such revision;
/// 3 = unknown flag.</returns>
function RunDocCoverageVerb: Integer;

implementation

uses
  DRagLint.Core.CmdArgs, System.SysUtils
  , System.JSON
  , System.Math
  , DRagLint.Core.CliError  // dl:unit DRagLint.Core.CliError accepted -- the text of an unknown flag is owned there for all verbs
  , DRagLint.Core.Interfaces
  , DRagLint.Index.Freshness
  , DRagLint.Index.Manifest
  , DRagLint.Doc.OwnText
  , DRagLint.Project.OwnRoots
  , DRagLint.Query.DocCoverage
  , DRagLint.Query.Vcs
  , DRagLint.Storage.SQLite
  , DRagLint.CLI.Common
  , DRagLint.CLI.HelpText
  ;

const
  VERB = 'doc-coverage';
  EXIT_OK = 0;
  EXIT_GATE = 1;
  EXIT_USAGE = 2;
  EXIT_UNKNOWN_FLAG = 3;
  FIRST_ARG = 2; { ParamStr(1) is the verb }
  PERCENT = 100;
  USAGE_LINE = 'usage: drag-lint doc-coverage (--db <file.sqlite> | --project <x.dproj>) [--unit <name>] [--under <pct>] ' +
    '[--missing] [--baseline <file.json>] [--write-baseline <file.json>] [--changed-since <rev>] [--fail-under <pct>] [--json]';
  STATE_TEXT: array[TDocState] of string = ('none', 'generated', 'own');

type
  TDocCoverageFlag = (dfDb, dfProject, dfUnit, dfUnder, dfMissing, dfBaseline, dfWriteBaseline, dfChangedSince, dfFailUnder,
    dfJson, dfHelp, dfOutputEncoding);

const
  /// <summary>The spelling of each flag; the docs-sync guard reads this table.</summary>
  DOC_COVERAGE_FLAG_NAMES: array[TDocCoverageFlag] of string = ('--db', '--project', '--unit', '--under', '--missing',
    '--baseline', '--write-baseline', '--changed-since', '--fail-under', '--json', '--help', '--output-encoding');
  VALUE_FLAGS = [dfDb, dfProject, dfUnit, dfUnder, dfBaseline, dfWriteBaseline, dfChangedSince, dfFailUnder, dfOutputEncoding];

type
  EDocCoverageUsage = class(Exception);
  EDocCoverageFlag = class(Exception);

  TOptions = record
    Values: array[TDocCoverageFlag] of string;
    Given: set of TDocCoverageFlag;
    function Has(AFlag: TDocCoverageFlag): Boolean;
    function Percentage(AFlag: TDocCoverageFlag): Double;
  end;

  TUnitRow = record
    Name: string;
    Own: Integer;
    Generated: Integer;
    Total: Integer;
    procedure Add(const AItem: TDocSurfaceItem);
    function Percentage: Double;
    function IsUnder(ALimit: Double): Boolean;
    function ToJson: TJSONObject;
  end;

  TAnswer = record
    Units: TArray<TUnitRow>;
    Sum: TUnitRow;
    Missing: TArray<TDocSurfaceItem>;
    { --baseline / --changed-since: the declarations without documentation that are new }
    Fresh: TArray<TDocSurfaceItem>;
    Outside: Integer;
    { files that changed after they were indexed: their numbers belong to the older text }
    Stale: Integer;
    { files outside the own roots of the project }
    Foreign: Integer;
    Passed: Boolean;
  end;

function TOptions.Has(AFlag: TDocCoverageFlag): Boolean;
begin
  Result:= AFlag in Given;
end;

function TOptions.Percentage(AFlag: TDocCoverageFlag): Double;
begin
  if not (TryStrToFloat(Values[AFlag], Result, TFormatSettings.Invariant) and InRange(Result, 0, PERCENT)) then
    raise EDocCoverageUsage.CreateFmt('%s needs a percentage from 0 to 100, not %s', [DOC_COVERAGE_FLAG_NAMES[AFlag], Values[AFlag]]);
end;

procedure TUnitRow.Add(const AItem: TDocSurfaceItem);
begin
  Inc(Total);
  if AItem.State = dsOwn then Inc(Own);
  if AItem.State = dsGenerated then Inc(Generated);
end;

function TUnitRow.Percentage: Double;
begin
  Result:= if Total = 0 then PERCENT else Own * PERCENT / Total;
end;

{ exact at the limit: 3 of 4 is not under 75 }
function TUnitRow.IsUnder(ALimit: Double): Boolean;
begin
  Result:= Own * PERCENT < ALimit * Total;
end;

function TUnitRow.ToJson: TJSONObject;
begin
  Result:= TJSONObject.Create;
  if Name <> '' then Result.AddPair('unit', Name);
  Result.AddPair('documented', TJSONNumber.Create(Own));
  Result.AddPair('generated_only', TJSONNumber.Create(Generated));
  Result.AddPair('none', TJSONNumber.Create(Total - Own - Generated));
  Result.AddPair('total', TJSONNumber.Create(Total));
  Result.AddPair('percent', TJSONNumber.Create(RoundTo(Percentage, -1)));
end;

function PercentText(AValue: Double): string;
begin
  Result:= Format('%.1f%%', [AValue], TFormatSettings.Invariant);
end;

function FlagOf(const AText: string): TDocCoverageFlag;
begin
  for Result:= Low(TDocCoverageFlag) to High(TDocCoverageFlag) do
    if AText = DOC_COVERAGE_FLAG_NAMES[Result] then Exit;
  if (AText = '-h') or (AText = '/?') then Exit(dfHelp);
  raise EDocCoverageFlag.Create(AText);
end;

function ReadOptions: TOptions;
begin
  Result:= Default(TOptions);
  var LArg: Integer:= FIRST_ARG;
  while LArg <= ParamCount do
  begin
    var LFlag: TDocCoverageFlag:= FlagOf(ParamStr(LArg));
    Include(Result.Given, LFlag);
    if LFlag in VALUE_FLAGS then
    begin
      Inc(LArg);
      if (LArg > ParamCount) or ParamStr(LArg).StartsWith('--') then
        raise EDocCoverageUsage.Create(DOC_COVERAGE_FLAG_NAMES[LFlag] + ' needs a value');
      Result.Values[LFlag]:= ParamStr(LArg);
    end;
    Inc(LArg);
  end;
end;

{ --db, else the index of --project: the section of the configuration that owns it, else the _D-RAG default }
function IndexPath(const AOptions: TOptions): string;
begin
  if AOptions.Has(dfDb) then Result:= ExpandFileName(AOptions.Values[dfDb])
  else if AOptions.Has(dfProject) then
  begin
    var LClaimants: TArray<string>;
    var LProject: string:= ExpandFileName(AOptions.Values[dfProject]);
    if ResolveOwnProjectDb(TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir), LProject, Result, LClaimants) = pdmAmbiguous then
    begin
      ReportAmbiguousProject(VERB, LProject, LClaimants);
      raise EDocCoverageUsage.Create('give --db');
    end;
  end
  else
    raise EDocCoverageUsage.Create('give --db <file.sqlite> or --project <x.dproj>');
  if not FileExists(Result) then raise EDocCoverageUsage.Create('no index at ' + Result + '; run drag-lint index first');
end;

{ The declarations whose line changed since the revision; AOutside counts those in files outside the working copy. }
function OnChangedLines(const ADbPath, ARevision: string; const AItems: TArray<TDocSurfaceItem>;
  out AOutside: Integer): TArray<TDocSurfaceItem>;
var
  LCopy: TVcsWorkingCopy;
  LChanged: IVcsChangedLines;
  LWhy: string;
begin
  Result:= nil;
  AOutside:= 0;
  if not FindWorkingCopy(ExtractFilePath(ADbPath), LCopy, LWhy) then raise EDocCoverageUsage.Create('--changed-since: ' + LWhy);
  if not ChangedLinesSince(LCopy, ARevision, LChanged, LWhy) then raise EDocCoverageUsage.Create('--changed-since: ' + LWhy);
  for var LItem: TDocSurfaceItem in AItems do
    if not LChanged.InWorkingCopy(LItem.Path) then Inc(AOutside)
    else if LChanged.IsChanged(LItem.Path, LItem.Line, LItem.Line) then Result:= Result + [LItem];
end;

function Undocumented(const AItems: TArray<TDocSurfaceItem>): TArray<TDocSurfaceItem>;
begin
  Result:= nil;
  for var LItem: TDocSurfaceItem in AItems do
    if LItem.State <> dsOwn then Result:= Result + [LItem];
end;

{ AItems is sorted by unit }
procedure CountUnits(const AItems: TArray<TDocSurfaceItem>; var AAnswer: TAnswer);
begin
  for var LItem: TDocSurfaceItem in AItems do
  begin
    if (Length(AAnswer.Units) = 0) or not SameText(AAnswer.Units[High(AAnswer.Units)].Name, LItem.UnitName) then
    begin
      var LRow: TUnitRow:= Default(TUnitRow);
      LRow.Name:= LItem.UnitName;
      AAnswer.Units:= AAnswer.Units + [LRow];
    end;
    AAnswer.Units[High(AAnswer.Units)].Add(LItem);
    AAnswer.Sum.Add(LItem);
  end;
end;

function OfUnit(const AItems: TArray<TDocSurfaceItem>; const AUnit: string): TArray<TDocSurfaceItem>;
begin
  Result:= nil;
  for var LItem: TDocSurfaceItem in AItems do
    if SameText(LItem.UnitName, AUnit) then Result:= Result + [LItem];
  if Length(Result) = 0 then raise EDocCoverageUsage.CreateFmt('no unit %s with a public declaration in this index', [AUnit]);
end;

function Gates(const AOptions: TOptions): Boolean;
begin
  Result:= AOptions.Given * [dfBaseline, dfChangedSince, dfFailUnder] <> [];
end;

function Measure(const AOptions: TOptions): TAnswer;
begin
  Result:= Default(TAnswer);
  var LDb: string:= IndexPath(AOptions);
  var LStore: ISymbolStore:= TSQLiteSymbolStore.CreateReadable(LDb);
  var LOwn: TOwnRoots:= TOwnRoots.Load(AnchorDirForDb(LDb));
  if LOwn.Error <> '' then raise EDocCoverageUsage.Create(LOwn.Error);
  var LItems: TArray<TDocSurfaceItem>:= DocSurface(LStore, LOwn, Result.Foreign);
  Result.Stale:= Length(ChangedFilePaths(LStore));
  if AOptions.Has(dfUnit) then LItems:= OfUnit(LItems, AOptions.Values[dfUnit]);
  CountUnits(LItems, Result);
  Result.Missing:= Undocumented(LItems);
  if AOptions.Has(dfWriteBaseline) then WriteDocBaseline(AOptions.Values[dfWriteBaseline], LItems);
  if AOptions.Given * [dfBaseline, dfChangedSince] <> [] then
  begin
    Result.Fresh:= Result.Missing;
    if AOptions.Has(dfBaseline) then Result.Fresh:= NotInDocBaseline(AOptions.Values[dfBaseline], Result.Fresh);
    if AOptions.Has(dfChangedSince) then
      Result.Fresh:= OnChangedLines(LDb, AOptions.Values[dfChangedSince], Result.Fresh, Result.Outside);
  end;
  Result.Passed:= (Length(Result.Fresh) = 0) and
    not (AOptions.Has(dfFailUnder) and Result.Sum.IsUnder(AOptions.Percentage(dfFailUnder)));
end;

function ItemsJson(const AItems: TArray<TDocSurfaceItem>): TJSONArray;
begin
  Result:= TJSONArray.Create;
  for var LItem: TDocSurfaceItem in AItems do
  begin
    var LRow: TJSONObject:= TJSONObject.Create;
    LRow.AddPair('name', LItem.Name);
    LRow.AddPair('kind', LItem.Kind);
    LRow.AddPair('file', LItem.Path);
    LRow.AddPair('line', TJSONNumber.Create(LItem.Line));
    LRow.AddPair('doc', STATE_TEXT[LItem.State]);
    Result.AddElement(LRow);
  end;
end;

function IsListed(const AOptions: TOptions; const ARow: TUnitRow): Boolean;
begin
  Result:= not AOptions.Has(dfUnder) or ARow.IsUnder(AOptions.Percentage(dfUnder));
end;

procedure WriteJson(const AOptions: TOptions; const AAnswer: TAnswer);
begin
  var LRoot: TJSONObject:= AAnswer.Sum.ToJson;
  try
    var LUnits: TJSONArray:= TJSONArray.Create;
    LRoot.AddPair('units', LUnits);
    for var LRow: TUnitRow in AAnswer.Units do
      if IsListed(AOptions, LRow) then LUnits.AddElement(LRow.ToJson);
    if AOptions.Has(dfMissing) then LRoot.AddPair('missing', ItemsJson(AAnswer.Missing));
    if AOptions.Given * [dfBaseline, dfChangedSince] <> [] then LRoot.AddPair('new_undocumented', ItemsJson(AAnswer.Fresh));
    if AOptions.Has(dfChangedSince) then LRoot.AddPair('outside_working_copy', TJSONNumber.Create(AAnswer.Outside));
    LRoot.AddPair('files_outside_own_roots', TJSONNumber.Create(AAnswer.Foreign));
    LRoot.AddPair('stale_files', TJSONNumber.Create(AAnswer.Stale));
    if Gates(AOptions) then LRoot.AddPair('passed', TJSONBool.Create(AAnswer.Passed));
    Writeln(LRoot.ToJSON);
  finally
    LRoot.Free;
  end;
end;

procedure WriteItems(const ATitle: string; const AItems: TArray<TDocSurfaceItem>);
begin
  Writeln(ATitle);
  for var LItem: TDocSurfaceItem in AItems do
    Writeln(Format('  %s(%d): %s %s%s', [LItem.Path, LItem.Line, LItem.Kind, LItem.Name,
      if LItem.State = dsGenerated then ' (generated text only)' else '']));
end;

procedure WriteText(const AOptions: TOptions; const AAnswer: TAnswer);
begin
  for var LRow: TUnitRow in AAnswer.Units do
    if IsListed(AOptions, LRow) then
      Writeln(Format('  %-48s %5d of %5d  %s', [LRow.Name, LRow.Own, LRow.Total, PercentText(LRow.Percentage)]));
  if AOptions.Has(dfMissing) then WriteItems('without documentation:', AAnswer.Missing);
  Writeln(Format('total: %d of %d public declaration(s) documented, %s; %d with generated text only, %d with no comment', [
    AAnswer.Sum.Own, AAnswer.Sum.Total, PercentText(AAnswer.Sum.Percentage), AAnswer.Sum.Generated,
    AAnswer.Sum.Total - AAnswer.Sum.Own - AAnswer.Sum.Generated]));
  if AOptions.Has(dfWriteBaseline) then
    Writeln(Format('baseline: %d declaration(s) without documentation -> %s', [Length(AAnswer.Missing), AOptions.Values[dfWriteBaseline]]));
  if AAnswer.Foreign > 0 then
    Writeln(Format('note: %d file(s) outside the own roots of the project are not counted', [AAnswer.Foreign]));
  if AAnswer.Stale > 0 then
    Writeln(Format('note: %d file(s) changed after they were indexed; run drag-lint index first', [AAnswer.Stale]));
  if AAnswer.Outside > 0 then
    Writeln(Format('note: %d declaration(s) without documentation are outside the working copy; whether they are new is unknown',
      [AAnswer.Outside]));
  if Length(AAnswer.Fresh) > 0 then WriteItems('new without documentation:', AAnswer.Fresh);
  if not Gates(AOptions) then Exit;
  if AAnswer.Passed then Writeln('gate passed')
  else if Length(AAnswer.Fresh) > 0 then
    Writeln(Format('gate FAILED: %d new declaration(s) without documentation', [Length(AAnswer.Fresh)]))
  else
    Writeln(Format('gate FAILED: %s is under %s%%', [PercentText(AAnswer.Sum.Percentage), AOptions.Values[dfFailUnder]]));
end;

function Usage(const AWhy: string): Integer;
begin
  Writeln(ErrOutput, 'ERROR: ' + VERB + ': ' + AWhy);
  Writeln(ErrOutput, USAGE_LINE);
  Result:= EXIT_USAGE;
end;

function RunDocCoverageVerb: Integer;
begin
  try
    var LOptions: TOptions:= ReadOptions;
    if LOptions.Has(dfHelp) then
    begin
      if not WriteVerbHelp(VERB) then Writeln(USAGE_LINE);
      Exit(EXIT_OK);
    end;
    { a bad number is refused before the index is read }
    for var LFlag: TDocCoverageFlag in [dfUnder, dfFailUnder] do
      if LOptions.Has(LFlag) then LOptions.Percentage(LFlag);
    var LAnswer: TAnswer:= Measure(LOptions);
    if LOptions.Has(dfJson) then WriteJson(LOptions, LAnswer) else WriteText(LOptions, LAnswer);
    Result:= if Gates(LOptions) and not LAnswer.Passed then EXIT_GATE else EXIT_OK;
  except
    on E: EDocCoverageFlag do
    begin
      WriteCliError(CLI_ERR_UNKNOWN_FLAG, 'Unknown argument: ' + E.Message, CommandLineWantsJson, 'flag', E.Message);
      Result:= EXIT_UNKNOWN_FLAG;
    end;
    on E: EDocCoverageUsage do Result:= Usage(E.Message);
    on E: EDocBaseline do Result:= Usage(E.Message);
    on E: EInOutError do Result:= Usage(E.Message);
  end;
end;

end.
