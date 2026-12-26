unit DRagLint.Report.RepairOrder;

{ drag-lint 2.8 -- lane RISK28: the repair order (`metrics --repair-order`): with many findings, where to start.
  Only units and routines WITH findings are ordered. The formula, printed in every form of the answer:

    priority = F x (1 + wC C + wK K + wS S + wT T)

    F  findings    sum over the rules found there: severity weight x tier weight x square root of the number of findings. The
                   root, because forty findings of one rule are mostly one decision made once.
    C  change      s / (s + half), s = the commits, each counting 1 for the newest commit of the history and half of that per half-life
                   of age. Unit: the commits of its file. Routine: the commits its lines come from (git blame, hg annotate, kept
                   beside the index); where a file was not read line by line, those of the file, and the entry says so.
    K  callers     n / (n + half); unit: units that use it; routine: distinct routines that call it.
    S  complexity  n / (n + half), n = cyclomatic complexity (unit: that of its hardest routine).
    T  not tested  routine: 1 - coverage where coverage was imported, else 0 when a test reaches it, else not known: that no
                   link was found proves nothing (a test may go through an interface or start a process).
                   unit: the mean of its measured routines, each weighing its complexity; without coverage not known.

  C, K, S and T lie between 0 and 1 and need no other unit of the project, so a number does not move because something else was
  repaired. A factor that is not known (no repository, no tests) is left out of the sum and named as not known. Weights, halves
  and the half-life come from "repair_order" in drag-lint-lint.json. }

interface

uses
  System.SysUtils, DRagLint.Report.ChangeHistory;

type
  /// <summary>A setting or an argument that cannot be used; the message names it.</summary>
  ERepairOrder = class(Exception);

  /// <summary>The factors that raise the weight of the findings.</summary>
  TRepairFactor = (rfChange, rfCallers, rfComplexity, rfNoTest);

  /// <summary>What decides the places: the priority, the number of findings, their weight F, C, or the count behind K or S.</summary>
  TRepairSort = (rsPriority, rsCount, rsFindings, rsChange, rsCallers, rsComplexity);

  /// <summary>The severities a finding can have.</summary>
  TRepairSeverity = (rsError, rsWarning, rsInfo, rsHint);

  /// <summary>The numbers of the formula.</summary>
  TRepairWeights = record
    /// <summary>What one finding of a severity weighs.</summary>
    Severity: array[TRepairSeverity] of Double;
    /// <summary>The tier weight of a rule whose fix the engine makes itself (fix_tier auto); every other rule has 1.</summary>
    AutomaticFix: Double;
    /// <summary>What each factor adds at its full value.</summary>
    Factor: array[TRepairFactor] of Double;
    /// <summary>The count at which a factor is one half; not used for rfNoTest.</summary>
    Half: array[TRepairFactor] of Double;
    /// <summary>After how many days a commit counts for half.</summary>
    HalfLifeDays: Double;
    /// <summary>The built-in numbers.</summary>
    class function Default: TRepairWeights; static;
    /// <summary>The built-in numbers with those of a config over them.</summary>
    /// <param name="pConfig">A drag-lint-lint.json; '' = the built-in numbers.</param>
    /// <returns>The numbers to use.</returns>
    /// <exception cref="ERepairOrder">The file is no JSON object, or its "repair_order" holds an unknown name, a value that is
    /// no number, a negative one, or 0 where the formula divides by it.</exception>
    class function Load(const pConfig: string): TRepairWeights; static;
  end;

  /// <summary>What to order, and with what.</summary>
  TRepairOptions = record
    /// <summary>The index.</summary>
    DbPath: string;
    /// <summary>A lint-all --json document; '' = run lint-all now.</summary>
    FindingsPath: string;
    /// <summary>Only the files under this path; '' = all.</summary>
    PathPrefix: string;
    /// <summary>The start of the history, a day or a revision; '' = all of it.</summary>
    Since: string;
    /// <summary>The index that holds the tests, coverage or both; '' = DbPath.</summary>
    TestDb: string;
    /// <summary>The config given on the command line; '' = the one of the project.</summary>
    ConfigPath: string;
    /// <summary>The config of the project, used for the weights when ConfigPath is ''; '' = there is none.</summary>
    ProjectConfig: string;
    /// <summary>The column that decides the places.</summary>
    Sort: TRepairSort;
    /// <summary>Gets the progress lines of the lint-all that runs without FindingsPath; nil = nobody listens.</summary>
    OnProgress: TProc<string>;
  end;

  /// <summary>One finding, as lint-all wrote it.</summary>
  TRepairFinding = record
    Rule: string;
    Severity: TRepairSeverity;
    Line: Integer;
    Message: string;
    /// <summary>Whether the rule has an automatic fix.</summary>
    AutomaticFix: Boolean;
  end;

  /// <summary>One unit or routine with its place in the order.</summary>
  TRepairEntry = record
    Name: string;
    FilePath: string;
    Line: Integer;
    Findings: TArray<TRepairFinding>;
    /// <summary>F of the formula.</summary>
    Weight: Double;
    /// <summary>C, K, S and T of the formula, 0..1.</summary>
    Factors: array[TRepairFactor] of Double;
    /// <summary>The factors that are known here; the others hold 0.</summary>
    Known: set of TRepairFactor;
    Priority: Double;
    /// <summary>The commits of the file, or with OwnChanges of the lines of the routine; newest first.</summary>
    Commits: TArray<TFileCommit>;
    /// <summary>Routine: True when Commits and C are its own, False when they are those of its file. Unit: False.</summary>
    OwnChanges: Boolean;
    /// <summary>Of Commits, those not older than one half-life.</summary>
    RecentCommits: Integer;
    /// <summary>Units that use the unit; routines that call the routine.</summary>
    Callers: Integer;
    /// <summary>Cyclomatic complexity (unit: of the hardest routine).</summary>
    Complexity: Integer;
    /// <summary>Unit: its routines that a test reaches; routine: 0.</summary>
    Reached: Integer;
    /// <summary>Unit: the qualified name of the hardest routine; '' for a routine.</summary>
    Hardest: string;
    Lines: Integer;
    /// <summary>The place when only the number of findings counts, 1 = most.</summary>
    PlaceByCount: Integer;
    /// <summary>The number of findings of a severity.</summary>
    /// <param name="pSeverity">The severity.</param>
    /// <returns>How many of Findings have it.</returns>
    function CountOf(pSeverity: TRepairSeverity): Integer;
    /// <summary>The rules found here with their counts, the heaviest first.</summary>
    /// <returns>Texts such as 'empty-except x3'.</returns>
    function Rules: TArray<string>;
    /// <summary>Why the entry stands where it stands.</summary>
    /// <param name="pIsUnit">Unit or routine.</param>
    /// <param name="pHalfLifeDays">The half-life, to say what "recent" means.</param>
    /// <returns>One line; what is not known is named.</returns>
    function Why(pIsUnit: Boolean; pHalfLifeDays: Double): string;
    /// <summary>The value the entry is sorted by.</summary>
    /// <param name="pSort">The column.</param>
    /// <returns>The value, the largest comes first; 0 for a change that is not known.</returns>
    function SortValue(pSort: TRepairSort): Double;
  end;

  /// <summary>The answer.</summary>
  TRepairReport = record
    Options: TRepairOptions;
    Weights: TRepairWeights;
    /// <summary>The config the weights came from; '' = built-in numbers.</summary>
    WeightsFrom: string;
    /// <summary>'lint-all run now' or the name of the document.</summary>
    Source: string;
    Units: TArray<TRepairEntry>;
    Routines: TArray<TRepairEntry>;
    FindingsTotal: Integer;
    /// <summary>Findings in files the index does not hold; not ordered.</summary>
    OutsideIndex: Integer;
    HistoryTools: string;
    Commits: Integer;
    CommitsLeftOut: Integer;
    OldestDay: string;
    NewestDay: string;
    TestMethods: Integer;
    /// <summary>The day the coverage was imported; '' = none was.</summary>
    CoverageDay: string;
    /// <summary>What was missing or could not be read, one line each.</summary>
    Notes: TArray<string>;
    /// <summary>The commands for the next step at an entry.</summary>
    /// <param name="pEntry">The entry.</param>
    /// <param name="pIsUnit">Unit or routine.</param>
    /// <returns>Command lines that can be pasted.</returns>
    function NextSteps(const pEntry: TRepairEntry; pIsUnit: Boolean): TArray<string>;
    /// <summary>The formula with the weights in use.</summary>
    /// <returns>'priority = F x (1 + 2 C + ...)'.</returns>
    function Formula: string;
    /// <summary>What F, C, K, S and T are, with the numbers in use.</summary>
    /// <returns>One line per letter.</returns>
    function Legend: TArray<string>;
  end;

const
  /// <summary>The letters of the factors in the formula.</summary>
  FACTOR_LETTERS: array[TRepairFactor] of string = ('C', 'K', 'S', 'T');
  /// <summary>The names of the factors in the config and the JSON answer.</summary>
  /// <summary>The sort columns as --sort takes them.</summary>
  SORT_NAMES: array[TRepairSort] of string = ('priority', 'count', 'findings', 'change', 'callers', 'complexity');
  FACTOR_NAMES: array[TRepairFactor] of string = ('change', 'callers', 'complexity', 'not_tested');
  /// <summary>The names of the severities.</summary>
  SEVERITY_NAMES: array[TRepairSeverity] of string = ('error', 'warning', 'info', 'hint');

/// <summary>Orders the units and routines of an index by where a repair pays most.</summary>
/// <param name="pOptions">What to order.</param>
/// <returns>The whole order; the writers cut it.</returns>
/// <exception cref="ERepairOrder">A setting, the findings or the start of the history cannot be used.</exception>
/// <exception cref="EMetricsError">The index cannot be read.</exception>
/// <remarks>Read-only for the index and the repository; keeps what it read of the history beside the index (RoutineHistoryPath). Without FindingsPath it runs lint-all as a child process, which takes as long as lint-all takes.</remarks>
function BuildRepairOrder(const pOptions: TRepairOptions): TRepairReport;

/// <summary>A number for people: up to pDigits decimals, no zeros at the end, always a point.</summary>
/// <param name="pValue">The number.</param>
/// <param name="pDigits">The most decimals.</param>
/// <returns>'2', '0.5', '13.62'.</returns>
function PlainNumber(pValue: Double; pDigits: Integer): string;

implementation

uses
  System.JSON, System.Math, System.IOUtils, System.Generics.Collections, System.Generics.Defaults,
  DRagLint.Core.Encoding, DRagLint.Core.Notices, DRagLint.Query.Metrics, DRagLint.Lint.Autofix, DRagLint.Lint.FixTier,
  DRagLint.CLI.Coverage, DRagLint.Charts.TestShow,
  DRagLint.Report.FindingsSource, DRagLint.Report.RoutineHistoryStore, DRagLint.Report.RoutineHistory,
  DRagLint.Report.TestReach; // dl:unit DRagLint.Report.TestReach accepted -- test_walk_depth: the legend prints the depth the walk uses

const
  CONFIG_KEY = 'repair_order';
  KEY_SEVERITY = 'severity';
  KEY_AUTOMATIC_FIX = 'automatic_fix';
  KEY_WEIGHTS = 'weights';
  KEY_HALF = 'half';
  KEY_HALF_LIFE = 'half_life_days';
  TIER_AUTOMATIC = 'auto'; { fix_tier of rules --json: the fix of the rule needs no look at the place }
  FULL = 1.0;
  PERCENT = 100;
  { change, callers, complexity, not tested. A file with 10 commits of today, a unit with 10 users or a routine with complexity 20 is halfway }
  BUILT_IN: TRepairWeights = (Severity: (10, 3, 1, 0.3); AutomaticFix: 0.5; Factor: (2, 1, 1, 0.5); Half: (10, 10, 20, 1); HalfLifeDays: 90);
  WEIGHT_DIGITS = 3;
  UNKNOWN_TOOL = '';
  LINE_HISTORY_FILES = 200; { a repair order is asked for the first places; git needs a start per file }

{ ---------- small helpers ---------- }

function PlainNumber(pValue: Double; pDigits: Integer): string;
begin
  Result:= FormatFloat('0.' + StringOfChar('#', pDigits), pValue, TFormatSettings.Invariant);
end;

function PathKey(const pPath: string): string;
begin
  Result:= pPath.Replace('/', '\').ToLowerInvariant;
end;

function Counted(pCount: Integer; const pOne, pMany: string): string;
begin
  Result:= Format('%d %s', [pCount, if pCount = 1 then pOne else pMany]);
end;

function Saturated(pValue, pHalf: Double): Double;
begin
  Result:= pValue / (pValue + pHalf);
end;

{ ---------- the weights ---------- }

class function TRepairWeights.Default: TRepairWeights;
begin
  Result:= BUILT_IN;
end;

function ConfigNumber(const pName: string; pValue: TJSONValue; pAboveZero: Boolean): Double;
begin
  if pValue is not TJSONNumber then
    raise ERepairOrder.CreateFmt('%s: %s needs a number', [CONFIG_KEY, pName]);
  Result:= TJSONNumber(pValue).AsDouble;
  if (Result < 0) or (pAboveZero and (Result = 0)) then
    raise ERepairOrder.CreateFmt('%s: %s must be %s', [CONFIG_KEY, pName, if pAboveZero then 'above 0' else '0 or more']);
end;

{ Reads one object of numbers; pTake gets the position of the name in pNames. }
procedure ReadNumbers(const pGroup: string; pValue: TJSONValue; const pNames: array of string; pAboveZero: Boolean; const pTake: TProc<Integer, Double>);
begin
  if pValue is not TJSONObject then
    raise ERepairOrder.CreateFmt('%s: %s needs an object', [CONFIG_KEY, pGroup]);
  for var Pair in TJSONObject(pValue) do
  begin
    var At:= -1;
    for var I:= 0 to High(pNames) do
      if pNames[I] = Pair.JsonString.Value then
        At:= I;
    if At < 0 then
      raise ERepairOrder.CreateFmt('%s: unknown name %s.%s (known: %s)', [CONFIG_KEY, pGroup, Pair.JsonString.Value, string.Join(', ', pNames)]);
    pTake(At, ConfigNumber(pGroup + '.' + pNames[At], Pair.JsonValue, pAboveZero));
  end;
end;

procedure ApplySettings(var pWeights: TRepairWeights; pSettings: TJSONObject);
begin
  var W:= pWeights;
  for var Pair in pSettings do
  begin
    var Name:= Pair.JsonString.Value;
    if Name = KEY_SEVERITY then
      ReadNumbers(Name, Pair.JsonValue, SEVERITY_NAMES, False,
        procedure(pAt: Integer; pNumber: Double) begin W.Severity[TRepairSeverity(pAt)]:= pNumber; end)
    else if Name = KEY_WEIGHTS then
      ReadNumbers(Name, Pair.JsonValue, FACTOR_NAMES, False,
        procedure(pAt: Integer; pNumber: Double) begin W.Factor[TRepairFactor(pAt)]:= pNumber; end)
    else if Name = KEY_HALF then
      ReadNumbers(Name, Pair.JsonValue, [FACTOR_NAMES[rfChange], FACTOR_NAMES[rfCallers], FACTOR_NAMES[rfComplexity]], True,
        procedure(pAt: Integer; pNumber: Double) begin W.Half[TRepairFactor(pAt)]:= pNumber; end)
    else if Name = KEY_AUTOMATIC_FIX then
      W.AutomaticFix:= ConfigNumber(Name, Pair.JsonValue, False)
    else if Name = KEY_HALF_LIFE then
      W.HalfLifeDays:= ConfigNumber(Name, Pair.JsonValue, True)
    else
      raise ERepairOrder.CreateFmt('%s: unknown name %s (known: %s)', [CONFIG_KEY, Name,
        string.Join(', ', [KEY_SEVERITY, KEY_AUTOMATIC_FIX, KEY_WEIGHTS, KEY_HALF, KEY_HALF_LIFE])]);
  end;
  pWeights:= W;
end;

class function TRepairWeights.Load(const pConfig: string): TRepairWeights;
begin
  Result:= Default;
  if pConfig = '' then
    Exit;
  var Root:= TJSONObject.ParseJSONValue(TSourceFile.ReadSettings(pConfig));
  try
    if Root is not TJSONObject then
      raise ERepairOrder.Create('the config is no JSON object, so its ' + CONFIG_KEY + ' cannot be read: ' + pConfig);
    var Settings:= TJSONObject(Root).GetValue(CONFIG_KEY);
    if not Assigned(Settings) then
      Exit;
    if Settings is not TJSONObject then
      raise ERepairOrder.Create(CONFIG_KEY + ' needs an object: ' + pConfig);
    ApplySettings(Result, TJSONObject(Settings));
  finally
    Root.Free;
  end;
end;

{ ---------- one entry ---------- }

function TRepairEntry.CountOf(pSeverity: TRepairSeverity): Integer;
begin
  Result:= 0;
  for var F in Findings do
    if F.Severity = pSeverity then
      Inc(Result);
end;

type
  { The findings of one rule with one severity at one entry. }
  TRuleGroup = record
    Rule: string;
    Severity: TRepairSeverity;
    AutomaticFix: Boolean;
    Count: Integer;
  end;

{ Heaviest severity first, then the most findings, then the name. }
function GroupsOf(const pFindings: TArray<TRepairFinding>): TArray<TRuleGroup>;
begin
  Result:= nil;
  var Places:= TDictionary<string, Integer>.Create;
  try
    for var F in pFindings do
    begin
      var Key:= F.Rule + '|' + SEVERITY_NAMES[F.Severity];
      var At: Integer;
      if not Places.TryGetValue(Key, At) then
      begin
        At:= Length(Result);
        Places.Add(Key, At);
        SetLength(Result, At + 1);
        Result[At].Rule:= F.Rule;
        Result[At].Severity:= F.Severity;
        Result[At].AutomaticFix:= F.AutomaticFix;
      end;
      Inc(Result[At].Count);
    end;
  finally
    Places.Free;
  end;
  TArray.Sort<TRuleGroup>(Result, TComparer<TRuleGroup>.Construct(
    function(const pA, pB: TRuleGroup): Integer
    begin
      Result:= Ord(pA.Severity) - Ord(pB.Severity);
      if Result = 0 then
        Result:= pB.Count - pA.Count;
      if Result = 0 then
        Result:= CompareText(pA.Rule, pB.Rule);
    end));
end;

function TRepairEntry.Rules: TArray<string>;
begin
  Result:= nil;
  for var G in GroupsOf(Findings) do
    Result:= Result + [if G.Count = 1 then G.Rule else Format('%s x%d', [G.Rule, G.Count])];
end;

function TRepairEntry.Why(pIsUnit: Boolean; pHalfLifeDays: Double): string;
const
  PLURALS: array[TRepairSeverity] of string = ('errors', 'warnings', 'infos', 'hints');
begin
  var Parts: TArray<string>:= [];
  for var S:= Low(TRepairSeverity) to High(TRepairSeverity) do
    if CountOf(S) > 0 then
      Parts:= Parts + [Counted(CountOf(S), SEVERITY_NAMES[S], PLURALS[S])];
  Result:= string.Join(', ', Parts) + ' of ' + Counted(Length(GroupsOf(Findings)), 'rule', 'rules');
  if rfChange not in Known then
    Result:= Result + '; history not known'
  else
    Result:= Result + (if pIsUnit then '; ' else if OwnChanges then '; its lines come from ' else '; not read line by line, its file has ') + Counted(Length(Commits), 'commit', 'commits') +
      (if Length(Commits) = 0 then '' else Format(', %d of them in the last %s days of the history', [RecentCommits, PlainNumber(pHalfLifeDays, 0)]));
  if pIsUnit then
    Result:= Result + '; ' + Counted(Callers, 'unit uses it', 'units use it') +
      (if Hardest = '' then '; no routine with a body' else Format('; hardest routine %s has complexity %d', [Hardest, Complexity]))
  else
    Result:= Result + '; ' + Counted(Callers, 'routine calls it', 'routines call it') + Format('; complexity %d', [Complexity]);
  if rfNoTest in Known then
    Result:= Result + (if (Factors[rfNoTest] = 0) and not pIsUnit then '; a test reaches it'
      else Format('; %d %% of its %s without coverage', [Round(Factors[rfNoTest] * PERCENT), if pIsUnit then 'complexity' else 'lines']))
  else if Reached > 0 then
    Result:= Result + '; a test reaches ' + Counted(Reached, 'of its routines', 'of its routines')
  else
    Result:= Result + '; tests not known';
end;

{ ---------- the report ---------- }

function Quoted(const pText: string): string;
begin
  Result:= '"' + pText + '"';
end;

function TRepairReport.NextSteps(const pEntry: TRepairEntry; pIsUnit: Boolean): TArray<string>;
begin
  var Db:= ' --db ' + Quoted(Options.DbPath);
  if pIsUnit then
  begin
    Result:= ['drag-lint lint ' + Quoted(pEntry.FilePath) + Db];
    if pEntry.Hardest <> '' then
      Result:= Result + ['drag-lint context --task ' + Quoted('modify ' + pEntry.Hardest) + Db];
  end
  else
    Result:= ['drag-lint context --task ' + Quoted('modify ' + pEntry.Name) + Db,
      'drag-lint query find-callers --qname ' + Quoted(pEntry.Name) + Db];
  if (TestMethods > 0) and not pIsUnit then
    Result:= Result + ['drag-lint ask tested-by --target ' + Quoted(pEntry.Name) + ' --db ' + Quoted(if Options.TestDb <> '' then Options.TestDb else Options.DbPath)];
end;

function TRepairReport.Formula: string;
begin
  var Parts: TArray<string>:= ['1'];
  for var F:= Low(TRepairFactor) to High(TRepairFactor) do
    Parts:= Parts + [PlainNumber(Weights.Factor[F], WEIGHT_DIGITS) + ' ' + FACTOR_LETTERS[F]];
  Result:= 'priority = F x (' + string.Join(' + ', Parts) + ')';
end;

function TRepairReport.Legend: TArray<string>;
begin
  var Severities: TArray<string>:= [];
  for var S:= Low(TRepairSeverity) to High(TRepairSeverity) do
    Severities:= Severities + [SEVERITY_NAMES[S] + ' ' + PlainNumber(Weights.Severity[S], WEIGHT_DIGITS)];
  Result:= [
    Format('F findings: for each rule its weight (%s; x %s when the rule has an automatic fix) x the square root of its number of findings, added up',
      [string.Join(', ', Severities), PlainNumber(Weights.AutomaticFix, WEIGHT_DIGITS)]),
    Format('C change: s / (s + %s), s = the commits of the file, the newest of the history counts 1, half of it per %s days of age. ' +
      'For a routine s = the commits its lines come from; a commit whose lines were all changed again is not counted. Where a file was not read ' +
      'line by line the routine has the C of the file and says so',
      [PlainNumber(Weights.Half[rfChange], WEIGHT_DIGITS), PlainNumber(Weights.HalfLifeDays, WEIGHT_DIGITS)]),
    Format('K callers: n / (n + %s), n = the units that use the unit, or the routines that call the routine', [PlainNumber(Weights.Half[rfCallers], WEIGHT_DIGITS)]),
    Format('S complexity: n / (n + %s), n = the cyclomatic complexity, for a unit that of its hardest routine', [PlainNumber(Weights.Half[rfComplexity], WEIGHT_DIGITS)]),
    Format('T not tested: with imported coverage the part not covered, for a unit the mean over its complexity; without it 0 for a routine that a DUnitX test reaches within %d calls. Else not known and left out: that no link was found does not prove that it is untested',
      [TEST_WALK_DEPTH])];
end;

{ ---------- the builder ---------- }

type
  { One run. Owns the dictionaries; one instance per call. }
  TRepairOrderBuilder = class  // dl:ok high-response@7c80 -- RISK28: one builder reads metrics, findings, history and tests; a split would only pass the same report around
  strict private
    FReport: TRepairReport;
    FMetrics: TMetricsReport;
    FHistory: TChangeHistory;
    FLines: TRoutineHistoryStore;
    { files.sha256 by path }
    FShas: TDictionary<string, string>;
    FReach: TTestReach;
    FUnitByPath: TDictionary<string, Integer>;
    FUnitByName: TDictionary<string, Integer>;
    { the routine rows of a file, by path }
    FRoutinesOf: TObjectDictionary<string, TList<Integer>>;
    FUnitFindings: TObjectDictionary<Integer, TList<TRepairFinding>>;
    FRoutineFindings: TObjectDictionary<Integer, TList<TRepairFinding>>;
    { per routine row: 0..1, or -1 = not known }
    FNoTest: TArray<Double>;
    { the routines whose FNoTest is a measured coverage }
    FMeasured: TArray<Boolean>;
    procedure Note(const pText: string);
    procedure LoadUnits;
    function UnitOf(const pPath: string): Integer;
    function RoutineAt(const pPath: string; pLine: Integer): Integer;
    procedure TakeFinding(pRow: TJSONObject);
    procedure LoadFindings;
    procedure LoadHistory;
    procedure LoadLineHistory;
    function CommitsOfRoutine(const pRow: TMetricRow; out pCommits: TArray<TFileCommit>): Boolean;
    procedure LoadTests;
    function WeightOf(const pFindings: TArray<TRepairFinding>): Double;
    procedure Rate(var pEntry: TRepairEntry; pNoTest: Double);
    class function NewEntry(const pRow: TMetricRow; const pFindings: TArray<TRepairFinding>): TRepairEntry; static;
    function UnitEntry(pUnit: Integer; const pFindings: TArray<TRepairFinding>): TRepairEntry;
    class procedure Order(var pEntries: TArray<TRepairEntry>; pSort: TRepairSort); static;
  public
    constructor Create(const pOptions: TRepairOptions);
    destructor Destroy; override;
    function Run: TRepairReport;
  end;

const
  NOT_KNOWN = -1.0;

constructor TRepairOrderBuilder.Create(const pOptions: TRepairOptions);
begin
  inherited Create;
  FReport:= Default(TRepairReport);
  FReport.Options:= pOptions;
  FShas:= TDictionary<string, string>.Create;
  FUnitByPath:= TDictionary<string, Integer>.Create;
  FUnitByName:= TDictionary<string, Integer>.Create;
  FRoutinesOf:= TObjectDictionary<string, TList<Integer>>.Create([doOwnsValues]);
  FUnitFindings:= TObjectDictionary<Integer, TList<TRepairFinding>>.Create([doOwnsValues]);
  FRoutineFindings:= TObjectDictionary<Integer, TList<TRepairFinding>>.Create([doOwnsValues]);
end;

destructor TRepairOrderBuilder.Destroy;
begin
  FRoutineFindings.Free;
  FUnitFindings.Free;
  FRoutinesOf.Free;
  FUnitByName.Free;
  FUnitByPath.Free;
  FShas.Free;
  FReach.Free;
  FLines.Free;
  FHistory.Free;
  inherited;
end;

procedure TRepairOrderBuilder.Note(const pText: string);
begin
  if pText <> '' then
    FReport.Notes:= FReport.Notes + [pText];
end;

procedure TRepairOrderBuilder.LoadUnits;
begin
  var Wanted:= DefaultMetricsOptions;
  Wanted.PathPrefix:= FReport.Options.PathPrefix;
  FMetrics:= LoadMetrics(FReport.Options.DbPath, Wanted);
  var Twice:= TDictionary<string, Boolean>.Create;
  try
    for var I:= 0 to High(FMetrics.Units) do
    begin
      var Path:= FMetrics.Units[I].FilePath;
      FUnitByPath.AddOrSetValue(PathKey(Path), I);
      if not FUnitByName.TryAdd(ExtractFileName(PathKey(Path)), I) then
        Twice.AddOrSetValue(ExtractFileName(PathKey(Path)), True);
    end;
    { a file name that two units have names neither }
    for var Name in Twice.Keys do
      FUnitByName.Remove(Name);
  finally
    Twice.Free;
  end;
  for var I:= 0 to High(FMetrics.Routines) do
  begin
    var Key:= PathKey(FMetrics.Routines[I].FilePath);
    var List: TList<Integer>;
    if not FRoutinesOf.TryGetValue(Key, List) then
    begin
      List:= TList<Integer>.Create;
      FRoutinesOf.Add(Key, List);
    end;
    List.Add(I);
  end;
end;

{ By path; a document of another checkout or machine by file name, as findings-map does. }
function TRepairOrderBuilder.UnitOf(const pPath: string): Integer;
begin
  if not FUnitByPath.TryGetValue(PathKey(pPath), Result) and
    ((FReport.Options.FindingsPath = '') or not FUnitByName.TryGetValue(ExtractFileName(PathKey(pPath)), Result)) then
    Result:= -1;
end;

{ The innermost routine whose body holds the line. }
function TRepairOrderBuilder.RoutineAt(const pPath: string; pLine: Integer): Integer;
begin
  Result:= -1;
  var List: TList<Integer>;
  if not FRoutinesOf.TryGetValue(PathKey(pPath), List) then
    Exit;
  for var I in List do
  begin
    var Row:= FMetrics.Routines[I];
    if (pLine >= Row.Line) and (pLine < Row.Line + Row.Lines) and ((Result < 0) or (Row.Lines < FMetrics.Routines[Result].Lines)) then
      Result:= I;
  end;
end;

procedure AddTo(pInto: TObjectDictionary<Integer, TList<TRepairFinding>>; pKey: Integer; const pFinding: TRepairFinding);
begin
  var List: TList<TRepairFinding>;
  if not pInto.TryGetValue(pKey, List) then
  begin
    List:= TList<TRepairFinding>.Create;
    pInto.Add(pKey, List);
  end;
  List.Add(pFinding);
end;

procedure TRepairOrderBuilder.TakeFinding(pRow: TJSONObject);
begin
  var Finding:= Default(TRepairFinding);
  Finding.Rule:= pRow.GetValue<string>('rule', '');
  if IsNoticeRule(Finding.Rule) then
    Exit;
  var Path:= pRow.GetValue<string>('file_path', '');
  if Path = '' then
    Exit; { a row about the run (a skipped rule), not about code }
  var UnitNo:= UnitOf(Path);
  if UnitNo < 0 then
  begin
    { with --in the other files are not asked for }
    if FReport.Options.PathPrefix = '' then
      Inc(FReport.OutsideIndex);
    Exit;
  end;
  Finding.Severity:= rsInfo;
  for var S:= Low(TRepairSeverity) to High(TRepairSeverity) do
    if SameText(SEVERITY_NAMES[S], pRow.GetValue<string>('severity', '')) then
      Finding.Severity:= S;
  Finding.Line:= pRow.GetValue<Integer>('start_line', 0);
  Finding.Message:= pRow.GetValue<string>('message', '');
  Finding.AutomaticFix:= RuleFixTier(Finding.Rule, IsFixableRule(Finding.Rule)) = TIER_AUTOMATIC;
  Inc(FReport.FindingsTotal);
  AddTo(FUnitFindings, UnitNo, Finding);
  var RoutineNo:= RoutineAt(FMetrics.Units[UnitNo].FilePath, Finding.Line);
  if RoutineNo >= 0 then
    AddTo(FRoutineFindings, RoutineNo, Finding);
end;

procedure TRepairOrderBuilder.LoadFindings;
begin
  var Doc: TJSONArray:= nil;
  try
    try
      if FReport.Options.FindingsPath <> '' then
      begin
        FReport.Source:= ExtractFileName(FReport.Options.FindingsPath);
        Doc:= ReadFindingsDocument(FReport.Options.FindingsPath);
      end
      else
      begin
        FReport.Source:= 'lint-all run now';
        var Said: string;
        Doc:= RunLintAllFindings(FReport.Options.DbPath, FReport.Options.ConfigPath, Said, FReport.Options.OnProgress);
        Note(Said);
      end;
    except
      on E: EFindingsSource do
        Exception.RaiseOuterException(ERepairOrder.Create(E.Message));
    end;
    for var Row in Doc do
      if Row is TJSONObject then
        TakeFinding(TJSONObject(Row));
  finally
    Doc.Free;
  end;
end;

procedure TRepairOrderBuilder.LoadHistory;
begin
  FHistory:= TChangeHistory.Create(FReport.Weights.HalfLifeDays);
  var Paths: TArray<string>:= [];
  for var No in FUnitFindings.Keys do
    Paths:= Paths + [FMetrics.Units[No].FilePath];
  TArray.Sort<string>(Paths);
  FHistory.Load(Paths, FReport.Options.Since);
  { a start that nothing understands is a mistake of the caller, not a missing history }
  if (FReport.Options.Since <> '') and (FHistory.Tools = UNKNOWN_TOOL) and (Length(FHistory.Problems) > 0) then
    raise ERepairOrder.Create('--since ' + FReport.Options.Since + ': ' + string.Join('; ', FHistory.Problems));
  FReport.HistoryTools:= FHistory.Tools;
  FReport.Commits:= FHistory.Commits;
  FReport.CommitsLeftOut:= FHistory.LeftOut;
  if FHistory.Newest > 0 then
  begin
    FReport.OldestDay:= UnixDay(FHistory.Oldest);
    FReport.NewestDay:= UnixDay(FHistory.Newest);
  end;
  for var Problem in FHistory.Problems do
    Note('history: ' + Problem);
end;

{ The files with findings in a routine, those with the heaviest findings first: when the limit does not reach for all of them, the
  routines at the end of the order keep the value of their file. }
procedure TRepairOrderBuilder.LoadLineHistory;
begin
  if FReport.HistoryTools = UNKNOWN_TOOL then
    Exit;
  FLines:= TRoutineHistoryStore.Create(FReport.Options.DbPath);
  for var F in LoadIndexedFiles(FReport.Options.DbPath) do
    FShas.AddOrSetValue(PathKey(F.Path), F.Sha);
  var Weights:= TDictionary<string, Double>.Create;
  try
    for var Pair in FRoutineFindings do
    begin
      var Path:= FMetrics.Routines[Pair.Key].FilePath;
      var Sum: Double;
      if not Weights.TryGetValue(Path, Sum) then
        Sum:= 0;
      if FHistory.Knows(Path) then
        Weights.AddOrSetValue(Path, Sum + WeightOf(Pair.Value.ToArray));
    end;
    var Order:= Weights.ToArray;
    TArray.Sort<TPair<string, Double>>(Order, TComparer<TPair<string, Double>>.Construct(
      function(const pA, pB: TPair<string, Double>): Integer
      begin
        Result:= CompareValue(pB.Value, pA.Value);
        if Result = 0 then
          Result:= CompareText(pA.Key, pB.Key);
      end));
    var Files: TArray<TIndexedFile>;
    SetLength(Files, Length(Order));
    for var I:= 0 to High(Order) do
    begin
      Files[I].Path:= Order[I].Key;
      FShas.TryGetValue(PathKey(Order[I].Key), Files[I].Sha);
    end;
    var Counts:= FLines.Refresh(Files, LINE_HISTORY_FILES, False);
    if Counts.Left > 0 then
      Note(Format('history: %d file(s) with findings were not read line by line, a run reads %d at most; the next run goes on, and routine-history --max-files 0 reads all',
        [Counts.Left, LINE_HISTORY_FILES]));
    if Counts.Stale > 0 then
      Note(Format('history: %d file(s) changed after they were indexed; their routines have the C of the file', [Counts.Stale]));
    for var Problem in FLines.Problems do
      Note('history: ' + Problem);
  finally
    Weights.Free;
  end;
end;

{ The commits the lines of a routine come from, as far as they are counted: not over MECHANICAL_FILES files, no merge, not before --since. }
function TRepairOrderBuilder.CommitsOfRoutine(const pRow: TMetricRow; out pCommits: TArray<TFileCommit>): Boolean;
begin
  pCommits:= nil;
  var Sha: string;
  if not Assigned(FLines) or not FHistory.Knows(pRow.FilePath) or not FShas.TryGetValue(PathKey(pRow.FilePath), Sha) then
    Exit(False);
  var History:= FLines.HistoryOf(pRow.FilePath, Sha, pRow.Line, pRow.Line + pRow.Lines - 1);
  Result:= History.Known;
  for var C in History.Commits do
  begin
    var Commit: TFileCommit;
    if FHistory.Find(C.Id, Commit) then
      pCommits:= pCommits + [Commit];
  end;
end;

procedure TRepairOrderBuilder.LoadTests;
begin
  SetLength(FNoTest, Length(FMetrics.Routines));
  var TestDb:= if FReport.Options.TestDb <> '' then FReport.Options.TestDb else FReport.Options.DbPath;
  FReach:= TTestReach.Create(TestDb);
  FReport.TestMethods:= FReach.Tests;
  SetLength(FMeasured, Length(FNoTest));
  for var I:= 0 to High(FNoTest) do
    FNoTest[I]:= if (FReach.Tests > 0) and (FReach.HopsTo(FMetrics.Routines[I].Name) >= 0) then 0.0 else NOT_KNOWN;
  if FReach.Tests = 0 then
    Note('tests: this index holds no DUnitX test; --coverage-db <index of the test project> names one that does');
  var Cov: TCoverageData;
  FReport.CoverageDay:= CoverageSidecarDate(TestDb);
  if FReport.CoverageDay = '' then
    Exit;
  if not LoadCoverageSidecar(TestDb, Cov) then
  begin
    FReport.CoverageDay:= '';
    Exit;
  end;
  var Files: TArray<string>:= [];
  for var U in FMetrics.Units do
    Files:= Files + [U.FilePath];
  { Match.Routines holds one row per routine row, in the same order }
  var Match:= MatchCoverage(FMetrics.Routines, Files, Cov);
  for var I:= 0 to Min(High(FNoTest), High(Match.Routines)) do
    if Match.Routines[I].HasData and (Match.Routines[I].Total > 0) then
    begin
      FMeasured[I]:= True;
      FNoTest[I]:= FULL - Match.Routines[I].Covered / Match.Routines[I].Total;
    end;
end;

function TRepairOrderBuilder.WeightOf(const pFindings: TArray<TRepairFinding>): Double;
begin
  Result:= 0;
  for var G in GroupsOf(pFindings) do
    Result:= Result + FReport.Weights.Severity[G.Severity] * (if G.AutomaticFix then FReport.Weights.AutomaticFix else FULL) * Sqrt(G.Count);
end;

{ Fills F, C, K, S, T and the priority from the counts of the entry. }
procedure TRepairOrderBuilder.Rate(var pEntry: TRepairEntry; pNoTest: Double);
begin
  pEntry.Weight:= WeightOf(pEntry.Findings);
  pEntry.Known:= [rfCallers, rfComplexity];
  if FHistory.Knows(pEntry.FilePath) then
  begin
    Include(pEntry.Known, rfChange);
    if not pEntry.OwnChanges then
      pEntry.Commits:= FHistory.CommitsOf(pEntry.FilePath);
    var Sum:= 0.0;
    for var C in pEntry.Commits do
    begin
      Sum:= Sum + C.Weight;
      if FHistory.IsRecent(C) then
        Inc(pEntry.RecentCommits);
    end;
    pEntry.Factors[rfChange]:= Saturated(Sum, FReport.Weights.Half[rfChange]);
  end;
  pEntry.Factors[rfCallers]:= Saturated(pEntry.Callers, FReport.Weights.Half[rfCallers]);
  pEntry.Factors[rfComplexity]:= Saturated(pEntry.Complexity, FReport.Weights.Half[rfComplexity]);
  if pNoTest >= 0 then
  begin
    Include(pEntry.Known, rfNoTest);
    pEntry.Factors[rfNoTest]:= pNoTest;
  end;
  var Raise_:= FULL;
  for var F:= Low(TRepairFactor) to High(TRepairFactor) do
    Raise_:= Raise_ + FReport.Weights.Factor[F] * pEntry.Factors[F];
  pEntry.Priority:= pEntry.Weight * Raise_;
end;

class function TRepairOrderBuilder.NewEntry(const pRow: TMetricRow; const pFindings: TArray<TRepairFinding>): TRepairEntry;
begin
  Result:= Default(TRepairEntry);
  Result.Name:= pRow.Name;
  Result.FilePath:= pRow.FilePath;
  Result.Line:= pRow.Line;
  Result.Lines:= pRow.Lines;
  Result.Callers:= Max(pRow.FanIn, 0);
  Result.Complexity:= pRow.CyclomaticMax;
  Result.Findings:= pFindings;
  TArray.Sort<TRepairFinding>(Result.Findings, TComparer<TRepairFinding>.Construct(
    function(const pA, pB: TRepairFinding): Integer
    begin
      Result:= Ord(pA.Severity) - Ord(pB.Severity);
      if Result = 0 then
        Result:= pA.Line - pB.Line;
      if Result = 0 then
        Result:= CompareText(pA.Rule, pB.Rule);
      if Result = 0 then
        Result:= CompareStr(pA.Message, pB.Message);
    end));
end;

function TRepairOrderBuilder.UnitEntry(pUnit: Integer; const pFindings: TArray<TRepairFinding>): TRepairEntry;
begin
  Result:= NewEntry(FMetrics.Units[pUnit], pFindings);
  var NotTested:= NOT_KNOWN;
  var Sum:= 0.0;
  var Whole:= 0;
  var List: TList<Integer>;
  if FRoutinesOf.TryGetValue(PathKey(Result.FilePath), List) then
    for var I in List do
    begin
      var Row:= FMetrics.Routines[I];
      if (Result.Hardest = '') and (Row.Cyclomatic = Result.Complexity) then
        Result.Hardest:= Row.Name;
      if FNoTest[I] = 0 then
        Inc(Result.Reached);
      if FMeasured[I] then
      begin
        Sum:= Sum + FNoTest[I] * Max(Row.Cyclomatic, 1);
        Inc(Whole, Max(Row.Cyclomatic, 1));
      end;
    end;
  if Whole > 0 then
    NotTested:= Sum / Whole;
  Rate(Result, NotTested);
end;

function TRepairEntry.SortValue(pSort: TRepairSort): Double;
begin
  Result:= 0;
  case pSort of
    rsPriority: Result:= Priority;
    rsCount: Result:= Length(Findings);
    rsFindings: Result:= Weight;
    rsChange: Result:= Factors[rfChange];
    rsCallers: Result:= Callers;
    rsComplexity: Result:= Complexity;
  end;
end;

function CompareNames(const pA, pB: TRepairEntry): Integer;
begin
  Result:= CompareText(pA.Name, pB.Name);
  if Result = 0 then
    Result:= CompareText(pA.FilePath, pB.FilePath);
  if Result = 0 then
    Result:= pA.Line - pB.Line;
end;

class procedure TRepairOrderBuilder.Order(var pEntries: TArray<TRepairEntry>; pSort: TRepairSort);
begin
  TArray.Sort<TRepairEntry>(pEntries, TComparer<TRepairEntry>.Construct(
    function(const pA, pB: TRepairEntry): Integer
    begin
      Result:= Length(pB.Findings) - Length(pA.Findings);
      if Result = 0 then
        Result:= CompareNames(pA, pB);
    end));
  for var I:= 0 to High(pEntries) do
    pEntries[I].PlaceByCount:= I + 1;
  TArray.Sort<TRepairEntry>(pEntries, TComparer<TRepairEntry>.Construct(
    function(const pA, pB: TRepairEntry): Integer
    begin
      Result:= CompareValue(pB.SortValue(pSort), pA.SortValue(pSort));
      if Result = 0 then
        Result:= CompareValue(pB.Priority, pA.Priority);
      if Result = 0 then
        Result:= CompareNames(pA, pB);
    end));
end;

function TRepairOrderBuilder.Run: TRepairReport;
begin
  FReport.WeightsFrom:= if FReport.Options.ConfigPath <> '' then FReport.Options.ConfigPath else FReport.Options.ProjectConfig;
  FReport.Weights:= TRepairWeights.Load(FReport.WeightsFrom);
  LoadUnits;
  LoadFindings;
  LoadHistory;
  LoadLineHistory;
  LoadTests;
  for var Pair in FUnitFindings do
    FReport.Units:= FReport.Units + [UnitEntry(Pair.Key, Pair.Value.ToArray)];
  for var Pair in FRoutineFindings do
  begin
    var Entry:= NewEntry(FMetrics.Routines[Pair.Key], Pair.Value.ToArray);
    Entry.OwnChanges:= CommitsOfRoutine(FMetrics.Routines[Pair.Key], Entry.Commits);
    Rate(Entry, FNoTest[Pair.Key]);
    FReport.Routines:= FReport.Routines + [Entry];
  end;
  Order(FReport.Units, FReport.Options.Sort);
  Order(FReport.Routines, FReport.Options.Sort);
  Result:= FReport;
end;

function BuildRepairOrder(const pOptions: TRepairOptions): TRepairReport;
begin
  var Builder:= TRepairOrderBuilder.Create(pOptions);
  try
    Result:= Builder.Run;
  finally
    Builder.Free;
  end;
end;

end.
