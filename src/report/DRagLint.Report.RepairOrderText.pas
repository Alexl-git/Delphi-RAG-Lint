unit DRagLint.Report.RepairOrderText;

{ drag-lint 2.8 -- lane RISK28: `metrics --repair-order` as text and as JSON. Pure: the report in, one text out. }

interface

uses
  DRagLint.Report.RepairOrder; // dl:unit DRagLint.Report.RepairOrder accepted -- the factor, severity and sort names belong to the model; every form of the answer prints the same ones

const
  /// <summary>Value of "schema" in the JSON answer; bumped only on a breaking change.</summary>
  REPAIR_ORDER_SCHEMA = 'repair-order/1';

/// <summary>The order as text.</summary>
/// <param name="pReport">The report.</param>
/// <param name="pTop">The entries per list; 0 = all.</param>
/// <returns>The formula, what was read, then the units and the routines, each with its reason and the next commands.</returns>
function RepairOrderText(const pReport: TRepairReport; pTop: Integer): string;

/// <summary>The order as one JSON document (schema repair-order/1).</summary>
/// <param name="pReport">The report.</param>
/// <param name="pTop">The entries per list; 0 = all. units_total and routines_total hold the whole numbers.</param>
/// <returns>The document; every entry holds all its findings and commits. A factor that is not known is null.</returns>
function RepairOrderJson(const pReport: TRepairReport; pTop: Integer): string;

/// <summary>What was read for the history, as one line.</summary>
/// <param name="pReport">The report.</param>
/// <returns>A line without its label.</returns>
function HistoryLine(const pReport: TRepairReport): string;

/// <summary>What was read about tests, as one line.</summary>
/// <param name="pReport">The report.</param>
/// <returns>A line without its label.</returns>
function TestsLine(const pReport: TRepairReport): string;

/// <summary>How many entries of a list are shown.</summary>
/// <param name="pCount">The length of the list.</param>
/// <param name="pTop">The limit; 0 = none.</param>
/// <returns>The smaller one.</returns>
function ShownCount(pCount, pTop: Integer): Integer;

implementation

uses
  System.SysUtils, System.JSON, System.Math, DRagLint.Core.JsonFile,
  DRagLint.Charts.Q.ChangeCoupling; // dl:unit DRagLint.Charts.Q.ChangeCoupling accepted -- mechanical_files is one limit for both reports

const
  JSON_DECIMALS = 3;
  SHORT_ID = 10;
  TEXT_COMMITS = 3;
  TEXT_RULES = 5;
  JSON_INDENT = 2;

function ShownCount(pCount, pTop: Integer): Integer;
begin
  Result:= if pTop = 0 then pCount else Min(pCount, pTop);
end;

function HistoryLine(const pReport: TRepairReport): string;
begin
  if pReport.HistoryTools = '' then
    Exit('none; the order stands without it (C is not known)');
  Result:= Format('%s, %d commit(s) counted, %s to %s; %d more left out, each touches over %d files',
    [pReport.HistoryTools, pReport.Commits, if pReport.OldestDay = '' then '-' else pReport.OldestDay,
     if pReport.NewestDay = '' then '-' else pReport.NewestDay, pReport.CommitsLeftOut, MECHANICAL_FILES]);
end;

function TestsLine(const pReport: TRepairReport): string;
begin
  Result:= if pReport.TestMethods = 0 then 'no test method in the index' else Format('%d test method(s) followed', [pReport.TestMethods]);
  Result:= Result + (if pReport.CoverageDay = '' then ', no coverage imported' else ', coverage imported ' + pReport.CoverageDay);
  if (pReport.TestMethods = 0) and (pReport.CoverageDay = '') then
    Result:= Result + '; the order stands without them (T is not known)';
end;

{ ---------- text ---------- }

function FactorText(const pEntry: TRepairEntry): string;
begin
  var Parts: TArray<string>:= ['F ' + PlainNumber(pEntry.Weight, 2)];
  for var F:= Low(TRepairFactor) to High(TRepairFactor) do
    Parts:= Parts + [FACTOR_LETTERS[F] + ' ' + (if F in pEntry.Known then PlainNumber(pEntry.Factors[F], 2) else 'not known')];
  Result:= string.Join('  ', Parts);
end;

function RulesText(const pEntry: TRepairEntry): string;
begin
  var Rules:= pEntry.Rules;
  Result:= string.Join(', ', Copy(Rules, 0, TEXT_RULES));
  if Length(Rules) > TEXT_RULES then
    Result:= Result + Format(' and %d more rule(s)', [Length(Rules) - TEXT_RULES]);
end;

function CommitsText(const pEntry: TRepairEntry): string;
begin
  var Parts: TArray<string>:= [];
  for var C in Copy(pEntry.Commits, 0, TEXT_COMMITS) do
    Parts:= Parts + [Copy(C.Id, 1, SHORT_ID) + ' ' + C.Day];
  Result:= string.Join(', ', Parts);
  if Length(pEntry.Commits) > TEXT_COMMITS then
    Result:= Result + Format(' and %d older', [Length(pEntry.Commits) - TEXT_COMMITS]);
end;

procedure AddList(pText: TStringBuilder; const pReport: TRepairReport; const pEntries: TArray<TRepairEntry>; pTop: Integer; pIsUnit: Boolean);
begin
  var Shown:= ShownCount(Length(pEntries), pTop);
  pText.AppendLine.AppendFormat('%s with findings: %d%s', [if pIsUnit then 'units' else 'routines', Length(pEntries),
    if Shown < Length(pEntries) then Format(', the first %d (--top 0 = all)', [Shown]) else '']).AppendLine;
  for var I:= 0 to Shown - 1 do
  begin
    var E:= pEntries[I];
    pText.AppendFormat('%3d. %s  priority %s  (by number of findings alone: place %d)', [I + 1, E.Name, PlainNumber(E.Priority, 1), E.PlaceByCount]).AppendLine;
    pText.AppendFormat('     why: %s', [E.Why(pIsUnit, pReport.Weights.HalfLifeDays)]).AppendLine;
    pText.AppendFormat('     at: %s:%d', [E.FilePath, E.Line]).AppendLine;
    pText.AppendFormat('     numbers: %s', [FactorText(E)]).AppendLine;
    pText.AppendFormat('     findings: %s', [RulesText(E)]).AppendLine;
    if Length(E.Commits) > 0 then
      pText.AppendFormat('     commits: %s', [CommitsText(E)]).AppendLine;
    for var Step in pReport.NextSteps(E, pIsUnit) do
      pText.AppendFormat('     next: %s', [Step]).AppendLine;
  end;
end;

function RepairOrderText(const pReport: TRepairReport; pTop: Integer): string;
begin
  var Text:= TStringBuilder.Create;
  try
    Text.AppendFormat('repair order: %s', [pReport.Options.DbPath]).AppendLine;
    Text.AppendFormat('findings: %d (%s)%s', [pReport.FindingsTotal, pReport.Source,
      if pReport.OutsideIndex = 0 then '' else Format('; %d more in files this index does not hold', [pReport.OutsideIndex])]).AppendLine;
    Text.AppendLine('history: ' + HistoryLine(pReport));
    Text.AppendLine('tests: ' + TestsLine(pReport));
    for var Note in pReport.Notes do
      Text.AppendLine('note: ' + Note);
    Text.AppendLine.AppendLine(pReport.Formula);
    for var Line in pReport.Legend do
      Text.AppendLine('  ' + Line);
    if pReport.Options.Sort <> rsPriority then
      Text.AppendLine('sorted by ' + SORT_NAMES[pReport.Options.Sort] + ' (--sort), not by priority');
    Text.AppendLine('An order to begin with, not a grade: the numbers compare places in this project and say nothing about its quality.');
    AddList(Text, pReport, pReport.Units, pTop, True);
    AddList(Text, pReport, pReport.Routines, pTop, False);
    Result:= Text.ToString;
  finally
    Text.Free;
  end;
end;

{ ---------- JSON ---------- }

function Number(pValue: Double): TJSONNumber;
begin
  Result:= TJSONNumber.Create(RoundTo(pValue, -JSON_DECIMALS));
end;

function Texts(const pItems: TArray<string>): TJSONArray;
begin
  Result:= TJSONArray.Create;
  for var Item in pItems do
    Result.Add(Item);
end;

function FindingsJson(const pEntry: TRepairEntry): TJSONArray;
begin
  Result:= TJSONArray.Create;
  for var F in pEntry.Findings do
    Result.AddElement(TJSONObject.Create.AddPair('rule', F.Rule).AddPair('severity', SEVERITY_NAMES[F.Severity]).AddPair('line', TJSONNumber.Create(F.Line))
      .AddPair('automatic_fix', TJSONBool.Create(F.AutomaticFix)).AddPair('message', F.Message));
end;

function CommitsJson(const pEntry: TRepairEntry): TJSONArray;
begin
  Result:= TJSONArray.Create;
  for var C in pEntry.Commits do
    Result.AddElement(TJSONObject.Create.AddPair('id', C.Id).AddPair('date', C.Day).AddPair('weight', Number(C.Weight)));
end;

function EntriesJson(const pReport: TRepairReport; const pEntries: TArray<TRepairEntry>; pTop: Integer; pIsUnit: Boolean): TJSONArray;
begin
  Result:= TJSONArray.Create;
  for var I:= 0 to ShownCount(Length(pEntries), pTop) - 1 do
  begin
    var E:= pEntries[I];
    var Row:= TJSONObject.Create;
    Result.AddElement(Row);
    Row.AddPair('place', TJSONNumber.Create(I + 1)).AddPair('place_by_count', TJSONNumber.Create(E.PlaceByCount));
    Row.AddPair('name', E.Name).AddPair('file', E.FilePath).AddPair('line', TJSONNumber.Create(E.Line));
    Row.AddPair('priority', Number(E.Priority)).AddPair('why', E.Why(pIsUnit, pReport.Weights.HalfLifeDays));
    var Factors:= TJSONObject.Create.AddPair('findings', Number(E.Weight));
    Row.AddPair('factors', Factors);
    for var F:= Low(TRepairFactor) to High(TRepairFactor) do
      if F in E.Known then
        Factors.AddPair(FACTOR_NAMES[F], Number(E.Factors[F]))
      else
        Factors.AddPair(FACTOR_NAMES[F], TJSONNull.Create);
    Row.AddPair('callers', TJSONNumber.Create(E.Callers)).AddPair('complexity', TJSONNumber.Create(E.Complexity));
    if pIsUnit then
      Row.AddPair('hardest_routine', E.Hardest);
    if not pIsUnit then
      Row.AddPair('change_from', if E.OwnChanges then 'routine' else 'file');
    Row.AddPair('lines', TJSONNumber.Create(E.Lines)).AddPair('recent_commits', TJSONNumber.Create(E.RecentCommits));
    Row.AddPair('findings', FindingsJson(E)).AddPair('commits', CommitsJson(E)).AddPair('next', Texts(pReport.NextSteps(E, pIsUnit)));
  end;
end;

function FormulaJson(const pReport: TRepairReport): TJSONObject;
begin
  Result:= TJSONObject.Create.AddPair('text', pReport.Formula).AddPair('legend', Texts(pReport.Legend)).AddPair('config', pReport.WeightsFrom);
  var Severity:= TJSONObject.Create;
  for var S:= Low(TRepairSeverity) to High(TRepairSeverity) do
    Severity.AddPair(SEVERITY_NAMES[S], Number(pReport.Weights.Severity[S]));
  Result.AddPair('severity', Severity).AddPair('automatic_fix', Number(pReport.Weights.AutomaticFix));
  var Weights:= TJSONObject.Create;
  var Half:= TJSONObject.Create;
  for var F:= Low(TRepairFactor) to High(TRepairFactor) do
  begin
    Weights.AddPair(FACTOR_NAMES[F], Number(pReport.Weights.Factor[F]));
    if F <> rfNoTest then
      Half.AddPair(FACTOR_NAMES[F], Number(pReport.Weights.Half[F]));
  end;
  Result.AddPair('weights', Weights).AddPair('half', Half).AddPair('half_life_days', Number(pReport.Weights.HalfLifeDays));
end;

function RepairOrderJson(const pReport: TRepairReport; pTop: Integer): string;
begin
  var Root:= TJSONObject.Create;
  try
    Root.AddPair('schema', REPAIR_ORDER_SCHEMA).AddPair('db', pReport.Options.DbPath).AddPair('source', pReport.Source).AddPair('sort', SORT_NAMES[pReport.Options.Sort]);
    Root.AddPair('findings_total', TJSONNumber.Create(pReport.FindingsTotal)).AddPair('findings_outside_index', TJSONNumber.Create(pReport.OutsideIndex));
    Root.AddPair('formula', FormulaJson(pReport));
    Root.AddPair('history', TJSONObject.Create.AddPair('state', if pReport.HistoryTools = '' then 'none' else 'read').AddPair('tools', pReport.HistoryTools)
      .AddPair('commits', TJSONNumber.Create(pReport.Commits)).AddPair('left_out', TJSONNumber.Create(pReport.CommitsLeftOut))
      .AddPair('from', pReport.OldestDay).AddPair('to', pReport.NewestDay));
    Root.AddPair('tests', TJSONObject.Create.AddPair('methods', TJSONNumber.Create(pReport.TestMethods)).AddPair('coverage_imported', pReport.CoverageDay));
    Root.AddPair('notes', Texts(pReport.Notes));
    Root.AddPair('units_total', TJSONNumber.Create(Length(pReport.Units))).AddPair('routines_total', TJSONNumber.Create(Length(pReport.Routines)));
    Root.AddPair('units', EntriesJson(pReport, pReport.Units, pTop, True));
    Root.AddPair('routines', EntriesJson(pReport, pReport.Routines, pTop, False));
    Result:= JsonDocText(Root, JSON_INDENT) + sLineBreak;
  finally
    Root.Free;
  end;
end;

end.
