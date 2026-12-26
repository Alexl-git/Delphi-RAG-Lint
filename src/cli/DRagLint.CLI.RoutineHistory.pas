unit DRagLint.CLI.RoutineHistory;

{ drag-lint 2.9 -- lane HISTORY29: the `routine-history` verb. Brings the history kept beside an index up to date (git blame / hg annotate for
  the files that changed) and lists who changed each routine last. Parses its own flags like `metrics`; the accepted flags are in ONE table
  named ROUTINE_HISTORY_FLAG_NAMES, which the docs-sync guard reads. }

interface

uses
  DRagLint.Report.RoutineHistoryStore;

type
  /// <summary>The flags `routine-history` accepts.</summary>
  TRoutineHistoryFlag = (rhDb, rhIn, rhName, rhTop, rhMaxFiles, rhNoNames, rhJson, rhHelp, rhOutputEncoding);

const
  /// <summary>The spelling of each flag; the docs-sync guard reads this table as the verb's accepted-flag set.</summary>
  ROUTINE_HISTORY_FLAG_NAMES: array[TRoutineHistoryFlag] of string = ('--db', '--in', '--name', '--top', '--max-files', '--no-names', '--json',
    '--help', '--output-encoding');

/// <summary>Runs the `routine-history` verb from the process command line (ParamStr(2) onwards).</summary>
/// <returns>0 = answered; 1 = no routine of the answer has a history, with the reason on stderr; 2 = usage, or the index cannot be read;
/// 3 = unknown flag.</returns>
/// <remarks>What was read goes to stderr, so the answer on stdout is the same every time. Writes the store beside the index and nothing
/// else.</remarks>
function RunRoutineHistoryVerb: Integer;

/// <summary>Says on stderr what a refresh did and what it could not do.</summary>
/// <param name="pVerb">The verb that ran it.</param>
/// <param name="pCounts">What it did.</param>
/// <param name="pStore">Names its problems.</param>
procedure ReportRefresh(const pVerb: string; const pCounts: TRefreshCounts; pStore: TRoutineHistoryStore);

implementation

uses
  System.SysUtils, System.JSON, System.Math, System.Generics.Collections, System.Generics.Defaults, Data.DB,
  DRagLint.Core.CliError, // dl:unit DRagLint.Core.CliError accepted -- the verb reports an unknown flag with the shared text every verb uses
  DRagLint.Core.JsonFile, DRagLint.CLI.HelpText, DRagLint.Report.ChangeHistory,
  DRagLint.Report.RoutineHistory; // dl:unit DRagLint.Report.RoutineHistory accepted -- history_limits is one text for every place that shows the numbers

const
  VERB = 'routine-history';
  SCHEMA = 'routine-history/1';
  EXIT_OK = 0;
  EXIT_NOTHING = 1;
  EXIT_USAGE = 2;
  EXIT_UNKNOWN_FLAG = 3;
  FIRST_ARG = 2; { ParamStr(1) is the verb }
  DEFAULT_TOP = 50;
  JSON_INDENT = 2;
  VALUE_FLAGS = [rhDb, rhIn, rhName, rhTop, rhMaxFiles, rhOutputEncoding];
  USAGE_LINE = 'usage: drag-lint routine-history --db <file.sqlite> [--in <path prefix>] [--name <part>] [--top <n>] [--max-files <n>] [--no-names] [--json]';

type
  ERoutineHistoryUsage = class(Exception);
  ERoutineHistoryFlag = class(Exception);

  TOptions = record
    DbPath, PathPrefix, NamePart: string;
    Top, MaxFiles: Integer;
    NoNames, Json, ShowHelp: Boolean;
  end;

procedure ReportRefresh(const pVerb: string; const pCounts: TRefreshCounts; pStore: TRoutineHistoryStore);
begin
  Writeln(ErrOutput, pVerb + ': history: ' + pCounts.Text);
  for var Problem in pStore.Problems do
    Writeln(ErrOutput, pVerb + ': history: ' + Problem);
end;

function FlagOf(const pText: string): TRoutineHistoryFlag;
begin
  for var F:= Low(TRoutineHistoryFlag) to High(TRoutineHistoryFlag) do
    if pText = ROUTINE_HISTORY_FLAG_NAMES[F] then
      Exit(F);
  if (pText = '-h') or (pText = '/?') then
    Exit(rhHelp);
  raise ERoutineHistoryFlag.Create(pText);
end;

function NumberOf(const pFlag, pValue: string): Integer;
begin
  if not TryStrToInt(pValue, Result) or (Result < 0) then
    raise ERoutineHistoryUsage.CreateFmt('%s needs a whole number, 0 = no limit, not %s', [pFlag, pValue]);
end;

function ReadOptions: TOptions;
begin
  Result:= Default(TOptions);
  Result.Top:= DEFAULT_TOP;
  Result.MaxFiles:= ROUTINE_HISTORY_MAX_FILES;
  var I:= FIRST_ARG;
  while I <= ParamCount do
  begin
    var Flag:= FlagOf(ParamStr(I));
    var Value:= '';
    if Flag in VALUE_FLAGS then
    begin
      if (I = ParamCount) or ParamStr(I + 1).StartsWith('--') then
        raise ERoutineHistoryUsage.Create(ParamStr(I) + ' needs a value');
      Inc(I);
      Value:= ParamStr(I);
    end;
    case Flag of
      rhDb: Result.DbPath:= ExpandFileName(Value);
      rhIn: Result.PathPrefix:= ExpandFileName(Value.Replace('/', '\'));
      rhName: Result.NamePart:= Value;
      rhTop: Result.Top:= NumberOf(ROUTINE_HISTORY_FLAG_NAMES[Flag], Value);
      rhMaxFiles: Result.MaxFiles:= NumberOf(ROUTINE_HISTORY_FLAG_NAMES[Flag], Value);
      rhNoNames: Result.NoNames:= True;
      rhJson: Result.Json:= True;
      rhHelp: Result.ShowHelp:= True;
      rhOutputEncoding: ; { taken before the dispatch }
    end;
    Inc(I);
  end;
  if Result.ShowHelp then
    Exit;
  if Result.DbPath = '' then
    raise ERoutineHistoryUsage.Create('give --db <file.sqlite>');
  if not FileExists(Result.DbPath) then
    raise ERoutineHistoryUsage.Create('no index at ' + Result.DbPath);
end;

function Wanted(const pRows: TArray<TRoutineRow>; const pOptions: TOptions): TArray<TRoutineRow>;
begin
  var Kept:= TList<TRoutineRow>.Create;
  try
    for var Row in pRows do
      if ((pOptions.PathPrefix = '') or Row.Source.Path.Replace('/', '\').StartsWith(pOptions.PathPrefix, True))
        and ((pOptions.NamePart = '') or Row.Name.ToLowerInvariant.Contains(pOptions.NamePart.ToLowerInvariant)) then
        Kept.Add(Row);
    Result:= Kept.ToArray;
  finally
    Kept.Free;
  end;
end;

{ Newest change first; routines that are not committed yet before all others, those without a history not at all. }
function Ordered(const pRows: TArray<TRoutineRow>): TArray<TRoutineRow>;
begin
  var Known:= TList<TRoutineRow>.Create;
  try
    for var Row in pRows do
      if Row.History.Known then
        Known.Add(Row);
    Result:= Known.ToArray;
  finally
    Known.Free;
  end;
  TArray.Sort<TRoutineRow>(Result, TComparer<TRoutineRow>.Construct(
    function(const pA, pB: TRoutineRow): Integer
    begin
      var A:= if Length(pA.History.Commits) = 0 then High(Int64) else pA.History.Commits[0].TimeUnix;
      var B:= if Length(pB.History.Commits) = 0 then High(Int64) else pB.History.Commits[0].TimeUnix;
      Result:= CompareValue(B, A);
      if Result = 0 then
        Result:= CompareText(pA.Name, pB.Name);
      if Result = 0 then
        Result:= CompareText(pA.Source.Path, pB.Source.Path);
      if Result = 0 then
        Result:= CompareValue(pA.First, pB.First);
    end));
end;

procedure WriteText(const pOptions: TOptions; const pRows: TArray<TRoutineRow>; pShown, pWithout: Integer; const pTools: string; pNames: TShownNames);
begin
  Writeln('routine history: ' + pOptions.DbPath);
  Writeln(Format('history: %s; %d routine(s) with a history, %d without', [pTools, Length(pRows), pWithout]));
  Writeln(HISTORY_LIMITS);
  Writeln('No measure of people: it tells whom to ask, not who works how much.');
  Writeln('');
  for var I:= 0 to pShown - 1 do
  begin
    Writeln(Format('%s  %s', [pRows[I].Name, HistoryText(pRows[I].History, pNames)]));
    Writeln(Format('    %s:%d', [pRows[I].Source.Path, pRows[I].First]));
  end;
  if pShown < Length(pRows) then
    Writeln(Format('the newest %d of %d (--top 0 = all)', [pShown, Length(pRows)]));
end;

procedure WriteJson(const pOptions: TOptions; const pRows: TArray<TRoutineRow>; pShown, pWithout: Integer; const pTools: string; pNames: TShownNames);
begin
  var Root:= TJSONObject.Create;
  try
    Root.AddPair('schema', SCHEMA).AddPair('db', pOptions.DbPath).AddPair('tools', pTools).AddPair('limits', HISTORY_LIMITS);
    Root.AddPair('names_hidden', TJSONBool.Create(pOptions.NoNames)).AddPair('routines_total', TJSONNumber.Create(Length(pRows)));
    Root.AddPair('without_history', TJSONNumber.Create(pWithout));
    var List:= TJSONArray.Create;
    Root.AddPair('routines', List);
    for var I:= 0 to pShown - 1 do
    begin
      var Row:= pRows[I];
      var Item:= TJSONObject.Create;
      List.AddElement(Item);
      Item.AddPair('name', Row.Name).AddPair('file', Row.Source.Path).AddPair('line', TJSONNumber.Create(Row.First));
      if Length(Row.History.Commits) = 0 then
        Item.AddPair('last_changed', TJSONNull.Create).AddPair('last_author', TJSONNull.Create).AddPair('last_commit', TJSONNull.Create)
      else
        Item.AddPair('last_changed', UnixDay(Row.History.Commits[0].TimeUnix)).AddPair('last_author', pNames.Shown(Row.History.Commits[0].Author))
          .AddPair('last_commit', Row.History.Commits[0].Id);
      Item.AddPair('changes', TJSONNumber.Create(Length(Row.History.Commits))).AddPair('people', TJSONNumber.Create(PeopleOf(Row.History)))
        .AddPair('lines_not_committed', TJSONNumber.Create(Row.History.Uncommitted));
    end;
    Writeln(JsonDocText(Root, JSON_INDENT));
  finally
    Root.Free;
  end;
end;

function Execute(const pOptions: TOptions): Integer;
begin
  var All:= LoadRoutineRows(pOptions.DbPath);
  var Rows:= Wanted(All, pOptions);
  if Length(Rows) = 0 then
  begin
    Writeln(ErrOutput, VERB + ': no routine with a body fits');
    Exit(EXIT_NOTHING);
  end;
  var Store:= TRoutineHistoryStore.Create(pOptions.DbPath);
  try
    var Counts:= Store.Refresh(FilesOfRoutines(Rows), pOptions.MaxFiles, Length(Rows) = Length(All));
    ReportRefresh(VERB, Counts, Store);
    FillHistories(Rows, Store);
    var Known:= Ordered(Rows);
    if Length(Known) = 0 then
      Exit(EXIT_NOTHING);
    var Shown:= if pOptions.Top = 0 then Length(Known) else Min(Length(Known), pOptions.Top);
    var Names:= TShownNames.Create(Store.Names, pOptions.NoNames);
    try
      if pOptions.Json then
        WriteJson(pOptions, Known, Shown, Length(Rows) - Length(Known), Store.Tools, Names)
      else
        WriteText(pOptions, Known, Shown, Length(Rows) - Length(Known), Store.Tools, Names);
    finally
      Names.Free;
    end;
    Result:= EXIT_OK;
  finally
    Store.Free;
  end;
end;

function RunRoutineHistoryVerb: Integer;
begin
  try
    var Options:= ReadOptions;
    if not Options.ShowHelp then
      Exit(Execute(Options));
    if not WriteVerbHelp(VERB) then
      Writeln(USAGE_LINE);
    Result:= EXIT_OK;
  except
    on E: ERoutineHistoryFlag do
    begin
      WriteCliError(CLI_ERR_UNKNOWN_FLAG, 'Unknown argument: ' + E.Message, CommandLineWantsJson, 'flag', E.Message);
      Result:= EXIT_UNKNOWN_FLAG;
    end;
    on E: ERoutineHistoryUsage do
    begin
      Writeln(ErrOutput, VERB + ': ' + E.Message);
      Writeln(ErrOutput, USAGE_LINE);
      Result:= EXIT_USAGE;
    end;
    on E: EDatabaseError do
    begin
      Writeln(ErrOutput, 'ERROR: ' + VERB + ': the index cannot be read: ' + E.Message);
      Result:= EXIT_USAGE;
    end;
  end;
end;

end.
