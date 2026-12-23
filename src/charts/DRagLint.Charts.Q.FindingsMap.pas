unit DRagLint.Charts.Q.FindingsMap;

{ drag-lint 1.66 -- lane CH2b: the chart question `findings-map` (`ask findings-map`).
  A treemap of the units of the index: the area of a rectangle is the unit's size (lines), its colour what the
  linter found in it. `hotspots` draws the same map coloured by complexity; this one is coloured by findings.

  Lint findings are NOT stored in an index (a finding exists only while `lint` runs), so the findings come from a
  lint-all run:
    --target project       the engine runs `drag-lint lint-all --db <idx> --json` itself (same exe, a child
                           process, 30 min timeout) and reads its stdout;
    --target <file.json>   a document `lint-all --json` wrote earlier (a bare array of findings).
  A finding belongs to the unit whose file path equals its file_path; when no path is equal, to the one unit of
  the same file name (a document written on another machine or worktree). A finding of a file the index does not
  hold is counted (OutsideIndex) and not drawn.

  Colour (--mode):
    density   (default) findings per 100 lines: 0 green, below 1 yellow, below 5 orange, 5 and above red;
    severity  the worst severity in the unit: none green, info / hint yellow, warning orange, error red;
    delta     (--to <old.json>, a second lint-all --json document) per unit, findings are matched by rule and
              message (not by line, so moved code is not new): new > 0 red, else fixed > 0 green, else grey.
  Size: the unit row's Lines of DRagLint.Query.Metrics (at least 1). Layout: the balanced treemap of `hotspots`
  (units by rank, the list cut where the running size passes half of the total, the cut along the longer side).
  Rank (what --cap keeps, default 60): findings (delta: new, then fixed) descending, then lines, then name.
  Output: findings_map.dot / svg / png / pdf plus findings_map.csv (every unit, drawn or not):
    unit,lines,findings,errors,warnings,infos,hints,density,worst,new,fixed,band,top_rules
  Counts: LeftCount = units drawn, RightCount = units with findings (delta: units with new findings).
  The id, its menu caption and its two count labels are a row of V156_QUESTIONS in DRagLint.Charts.Question. }

interface

const
  /// <summary>The registered question id.</summary>
  FINDINGS_MAP_ID = 'findings-map';

implementation

uses
  System.SysUtils, System.Classes, System.IOUtils, System.Math, System.JSON, System.Generics.Collections,
  System.Generics.Defaults, DRagLint.Charts.Question, DRagLint.Charts.Text, DRagLint.Charts.Dot,
  DRagLint.Charts.Process, DRagLint.Query.Metrics,
  DRagLint.Storage.FileMembership { DlOnlyActive: the child lint-all inherits --dl-only };

const
  DEFAULT_CAP = 60;
  CANVAS_W = 14.0;
  CANVAS_H = 8.0;
  GAP = 0.03;
  HALF = 2;
  PER_LINES = 100;
  LOW_DENSITY = 1.0;
  HIGH_DENSITY = 5.0;
  TOP_RULES = 3;
  RANK_NONE = 0;
  RANK_INFO = 1;
  RANK_WARNING = 2;
  RANK_ERROR = 3;
  LINT_TIMEOUT_MS = 30 * 60 * 1000;
  LINT_EXIT_FINDINGS = 1;
  BASE_NAME = 'findings_map';
  CSV_NAME = 'findings_map.csv';
  CSV_HEADER = 'unit,lines,findings,errors,warnings,infos,hints,density,worst,new,fixed,band,top_rules';
  TARGET_PROJECT = 'project';
  MODE_DENSITY = 'density';
  MODE_SEVERITY = 'severity';
  MODE_DELTA = 'delta';
  SEV_ERROR = 'error';
  SEV_WARNING = 'warning';
  SEV_INFO = 'info';
  SEV_HINT = 'hint';
  { The run-level note row lint-all --json appends when no platform library is attached (rule id, empty file_path):
    not a finding, so it is skipped by its rule id. Mirrors LIBRARY_RULES_ROW in DRagLint.CLI. }
  NOTE_ROW_LIBRARY_RULES = 'library-rules-not-run';
  { The note row for checks withheld on shared units; skipped the same way. Mirrors SHARED_WITHHELD_ROW in DRagLint.CLI. }
  NOTE_ROW_SHARED_WITHHELD = 'shared-unit-checks-withheld';
  { 2.4: the edge-census note row (lint-edges); skipped the same way. Mirrors EDGES_ROW in DRagLint.CLI.EdgeMode. }
  NOTE_ROW_EDGES = 'lint-edges';
  BAND_GREEN = 'green';
  BAND_YELLOW = 'yellow';
  BAND_ORANGE = 'orange';
  BAND_RED = 'red';
  BAND_GREY = 'grey';
  GREEN_FILL = '#E2F1EF';
  YELLOW_FILL = '#FFF4CC';
  ORANGE_FILL = '#FBD9B5';
  RED_FILL = '#F4B6BC';
  GREY_FILL = '#EEF0F3';
  NOTE_INK = '#5B6674';

type
  /// <summary>What one unit holds: its metrics row, finding counts and where its rectangle goes.</summary>
  TFmTile = record
    Row: TMetricRow;
    Findings, Errors, Warnings, Infos, Hints, NewCount, FixedCount: Integer;
    Worst, Band, TopRules: string;
    Density: Double;
    Size: Int64;
    X, Y, W, H: Double;
  end;

  /// <summary>Rule|message -> count, per unit key (the lower-case file path of the unit).</summary>
  TFmKeyCounts = TObjectDictionary<string, TDictionary<string, Integer>>;

  /// <summary>One run of the question.</summary>
  /// <remarks>Owns every dictionary; one instance per Emit call.</remarks>
  TFindingsMap = class  // dl:ok high-response@ff40 -- REVIEWED 2026-12-03 CH2b: one chart question end to end (read findings, match units, classify, csv, dot), like hotspots/container-map; the response set is the charts helpers and the JSON reader it uses
  strict private
    FArgs: TQuestionArgs;
    FOutDir, FMode, FSource: string;
    FTiles: TArray<TFmTile>;
    FByPath: TDictionary<string, Integer>;
    FByName: TDictionary<string, Integer>;
    FNow, FOld: TFmKeyCounts;
    FRules: TObjectDictionary<Integer, TDictionary<string, Integer>>;
    FOutside, FFindings, FHidden, FExpected: Integer;
    class function ReadDocument(const pPath: string): TJSONArray; static;
    function RunLintAll: TJSONArray;
    function TileOf(const pFilePath: string): Integer;
    procedure LoadUnits;
    procedure Count(pDoc: TJSONArray; pInto: TFmKeyCounts; pTally: Boolean);
    procedure Delta;
    procedure Classify;
    procedure RankAndCap;
    procedure WriteCsv;
    function BuildDot: string;
  public
    constructor Create(const pArgs: TQuestionArgs; const pOutDir: string);
    destructor Destroy; override;
    function Run: TChartResult;
  end;

function Num(pValue: Double): string;
begin
  Result:= Format('%.4f', [pValue], TFormatSettings.Invariant);
end;

function CsvText(const pS: string): string;
begin
  Result:= if pS.Contains(',') or pS.Contains('"') then '"' + pS.Replace('"', '""') + '"' else pS;
end;

function FillOf(const pBand: string): string;
begin
  if pBand = BAND_RED then
    Result:= RED_FILL
  else if pBand = BAND_ORANGE then
    Result:= ORANGE_FILL
  else if pBand = BAND_YELLOW then
    Result:= YELLOW_FILL
  else if pBand = BAND_GREY then
    Result:= GREY_FILL
  else
    Result:= GREEN_FILL;
end;

function SeverityRank(const pSeverity: string): Integer;
begin
  if pSeverity = SEV_ERROR then
    Result:= RANK_ERROR
  else if pSeverity = SEV_WARNING then
    Result:= RANK_WARNING
  else if pSeverity = '' then
    Result:= RANK_NONE
  else
    Result:= RANK_INFO;
end;

function JsonStr(pObj: TJSONObject; const pName: string): string;
begin
  var V:= pObj.GetValue(pName);
  Result:= if V <> nil then V.Value else '';
end;

{ Cuts tiles pLo..pHi (in rank order) into the rectangle: the list is split where the running size first reaches
  half of the total, the rectangle along its longer side in that proportion (the hotspots layout). }
procedure Slice(var pTiles: TArray<TFmTile>; pLo, pHi: Integer; pX, pY, pW, pH: Double);
begin
  if pLo = pHi then
  begin
    pTiles[pLo].X:= pX;  // dl:ok index-possibly-out-of-range@51bc -- REVIEWED 2026-12-03 CH2b: Slice is only called with 0 <= pLo <= pHi <= High(pTiles); BuildDot skips the call for an empty list
    pTiles[pLo].Y:= pY;
    pTiles[pLo].W:= pW;
    pTiles[pLo].H:= pH;
    Exit;
  end;
  var Total: Int64:= 0;
  for var K:= pLo to pHi do
    Inc(Total, pTiles[K].Size);
  var Acc: Int64:= pTiles[pLo].Size;
  var Cut:= pLo;
  while (Cut < pHi - 1) and (Acc * HALF < Total) do
  begin
    Inc(Cut);  // dl:ok index-possibly-out-of-range@dc5c -- REVIEWED 2026-12-03 CH2b: the loop condition keeps Cut < pHi, so Cut stays inside pLo..pHi
    Inc(Acc, pTiles[Cut].Size);
  end;
  var Frac:= Acc / Total;
  if pW >= pH then
  begin
    Slice(pTiles, pLo, Cut, pX, pY, pW * Frac, pH);
    Slice(pTiles, Cut + 1, pHi, pX + pW * Frac, pY, pW - pW * Frac, pH);
  end
  else
  begin
    Slice(pTiles, pLo, Cut, pX, pY, pW, pH * Frac);
    Slice(pTiles, Cut + 1, pHi, pX, pY + pH * Frac, pW, pH - pH * Frac);
  end;
end;

constructor TFindingsMap.Create(const pArgs: TQuestionArgs; const pOutDir: string);
begin
  inherited Create;
  FArgs:= pArgs;
  FOutDir:= pOutDir;
  FByPath:= TDictionary<string, Integer>.Create;
  FByName:= TDictionary<string, Integer>.Create;
  FNow:= TFmKeyCounts.Create([doOwnsValues]);
  FOld:= TFmKeyCounts.Create([doOwnsValues]);
  FRules:= TObjectDictionary<Integer, TDictionary<string, Integer>>.Create([doOwnsValues]);
end;

destructor TFindingsMap.Destroy;
begin
  FRules.Free;
  FOld.Free;
  FNow.Free;
  FByName.Free;
  FByPath.Free;
  inherited;
end;

// the parsed array; the caller owns it. Anything else is freed here and refused.
function ParseFindings(const pText, pWhat: string): TJSONArray;
begin
  var Value:= TJSONObject.ParseJSONValue(pText);
  if Value is TJSONArray then
    Exit(TJSONArray(Value));
  Value.Free;
  raise EChartsQuestion.Create('findings-map: ' + pWhat + ' is not a lint-all --json findings array ' +
    '(a bare JSON array of {rule, severity, file_path, ...}); write one with: drag-lint lint-all --db <idx> --json > f.json');
end;

class function TFindingsMap.ReadDocument(const pPath: string): TJSONArray;
begin
  if not TFile.Exists(pPath) then
    raise EChartsQuestion.CreateFmt('findings-map: cannot read the findings document "%s" (no such file). ' +
      'Pass --target project to lint now, or a file written by lint-all --json.', [pPath]);
  var Text:= TFile.ReadAllText(pPath, TEncoding.UTF8);
  Result:= ParseFindings(Text.Trim, pPath);
end;

function TFindingsMap.RunLintAll: TJSONArray;
var
  Run: TProcessResult;
begin
  var Line:= QuoteArg(ParamStr(0)) + ' lint-all --db ' + QuoteArg(FArgs.GuardedDb) + ' --json';
  if DlOnlyActive then
  begin
    Line:= Line + ' --dl-only'; { 2.4: the map of an ask --dl-only reads no DelphiLSP data either }
  end;
  if not RunCapture(Line, '', LINT_TIMEOUT_MS, Run) then
    raise EChartsQuestion.Create('findings-map: cannot start lint-all: ' + Line);
  if Run.TimedOut or ((Run.ExitCode <> 0) and (Run.ExitCode <> LINT_EXIT_FINDINGS)) then
    raise EChartsQuestion.CreateFmt('findings-map: lint-all did not run (exit %d%s): %s',
      [Run.ExitCode, if Run.TimedOut then ', timed out' else '', Run.StdErr.Trim]);
  var Text:= Run.StdOut;
  var At:= Text.IndexOf('[');
  if At < 0 then
    raise EChartsQuestion.Create('findings-map: lint-all wrote no findings array: ' + Text.Trim);
  Result:= ParseFindings(Text.Substring(At), 'the lint-all output');
end;

procedure TFindingsMap.LoadUnits;
begin
  var Report:= LoadMetrics(FArgs.GuardedDb, DefaultMetricsOptions);
  var Names:= TDictionary<string, Integer>.Create;
  try
    for var U in Report.Units do
    begin
      var T:= Default(TFmTile);
      T.Row:= U;
      T.Size:= Max(U.Lines, 1);
      FTiles:= FTiles + [T];
      var K:= High(FTiles);
      FByPath.AddOrSetValue(U.FilePath.ToLowerInvariant, K);
      var N:= ExtractFileName(U.FilePath).ToLowerInvariant;
      var Seen: Integer;
      if Names.TryGetValue(N, Seen) then
        Names[N]:= Seen + 1
      else
        Names.Add(N, 1);
      FByName.AddOrSetValue(N, K);
    end;
    // a file name two units share names neither
    for var P in Names do
      if P.Value > 1 then
        FByName.Remove(P.Key);
  finally
    Names.Free;
  end;
end;

function TFindingsMap.TileOf(const pFilePath: string): Integer;
begin
  if FByPath.TryGetValue(pFilePath.ToLowerInvariant, Result) then
    Exit;
  if not FByName.TryGetValue(ExtractFileName(pFilePath).ToLowerInvariant, Result) then
    Result:= -1;
end;

procedure Bump(pInto: TDictionary<string, Integer>; const pKey: string);
begin
  var N: Integer;
  if pInto.TryGetValue(pKey, N) then
    pInto[pKey]:= N + 1
  else
    pInto.Add(pKey, 1);
end;

procedure TFindingsMap.Count(pDoc: TJSONArray; pInto: TFmKeyCounts; pTally: Boolean);
begin
  for var V in pDoc do
  begin
    if V is not TJSONObject then
      Continue;
    var O:= TJSONObject(V);
    var RuleId: string:= JsonStr(O, 'rule');
    if (RuleId = NOTE_ROW_LIBRARY_RULES) or (RuleId = NOTE_ROW_SHARED_WITHHELD) or (RuleId = NOTE_ROW_EDGES) then
    begin
      Continue; { 1.71 / 2.4: run notes, not findings }
    end;
    var K:= TileOf(JsonStr(O, 'file_path'));
    if K < 0 then
    begin
      if pTally then
        Inc(FOutside);
      Continue;
    end;
    var Rule:= JsonStr(O, 'rule');
    var Key:= FTiles[K].Row.FilePath.ToLowerInvariant;
    var Keys: TDictionary<string, Integer>;
    if not pInto.TryGetValue(Key, Keys) then
    begin
      Keys:= TDictionary<string, Integer>.Create;
      pInto.Add(Key, Keys);
    end;
    Bump(Keys, Rule + '|' + JsonStr(O, 'message'));
    if not pTally then
      Continue;
    Inc(FFindings);
    var Sev:= JsonStr(O, 'severity').ToLowerInvariant;
    Inc(FTiles[K].Findings);
    if Sev = SEV_ERROR then Inc(FTiles[K].Errors)
    else if Sev = SEV_WARNING then Inc(FTiles[K].Warnings)
    else if Sev = SEV_HINT then Inc(FTiles[K].Hints)
    else Inc(FTiles[K].Infos);
    var Shown:= if Sev = SEV_HINT then SEV_HINT else if SeverityRank(Sev) = RANK_INFO then SEV_INFO else Sev;
    if SeverityRank(Shown) > SeverityRank(FTiles[K].Worst) then
      FTiles[K].Worst:= Shown;
    var Rules: TDictionary<string, Integer>;
    if not FRules.TryGetValue(K, Rules) then
    begin
      Rules:= TDictionary<string, Integer>.Create;
      FRules.Add(K, Rules);
    end;
    Bump(Rules, Rule);
  end;
end;

procedure TFindingsMap.Delta;
begin
  for var K:= 0 to High(FTiles) do
  begin
    var Key:= FTiles[K].Row.FilePath.ToLowerInvariant;
    var NowKeys, OldKeys: TDictionary<string, Integer>;
    if not FNow.TryGetValue(Key, NowKeys) then NowKeys:= nil;
    if not FOld.TryGetValue(Key, OldKeys) then OldKeys:= nil;
    if NowKeys <> nil then
      for var P in NowKeys do
      begin
        var Was: Integer;
        if (OldKeys = nil) or not OldKeys.TryGetValue(P.Key, Was) then Was:= 0;
        Inc(FTiles[K].NewCount, Max(P.Value - Was, 0));
      end;
    if OldKeys <> nil then
      for var P in OldKeys do
      begin
        var Cur: Integer;
        if (NowKeys = nil) or not NowKeys.TryGetValue(P.Key, Cur) then Cur:= 0;
        Inc(FTiles[K].FixedCount, Max(P.Value - Cur, 0));
      end;
  end;
end;

function TopRulesText(pRules: TDictionary<string, Integer>): string;
begin
  Result:= '';
  if pRules = nil then
    Exit;
  var Pairs:= pRules.ToArray;
  TArray.Sort<TPair<string, Integer>>(Pairs, TComparer<TPair<string, Integer>>.Construct(
    function(const pA, pB: TPair<string, Integer>): Integer
    begin
      Result:= CompareValue(pB.Value, pA.Value);
      if Result = 0 then
        Result:= CompareText(pA.Key, pB.Key);
    end));
  for var K:= 0 to Min(High(Pairs), TOP_RULES - 1) do
    Result:= Result + (if Result <> '' then '; ' else '') + Format('%s x%d', [Pairs[K].Key, Pairs[K].Value]);
end;

procedure TFindingsMap.Classify;
begin
  for var K:= 0 to High(FTiles) do
  begin
    var T:= FTiles[K];
    T.Density:= T.Findings * PER_LINES / T.Size;
    if FMode = MODE_DELTA then
      T.Band:= if T.NewCount > 0 then BAND_RED else if T.FixedCount > 0 then BAND_GREEN else BAND_GREY
    else if FMode = MODE_SEVERITY then
      case SeverityRank(T.Worst) of
        RANK_NONE: T.Band:= BAND_GREEN;
        RANK_INFO: T.Band:= BAND_YELLOW;
        RANK_WARNING: T.Band:= BAND_ORANGE;
      else
        T.Band:= BAND_RED;
      end
    else if T.Findings = 0 then
      T.Band:= BAND_GREEN
    else if T.Density < LOW_DENSITY then
      T.Band:= BAND_YELLOW
    else if T.Density < HIGH_DENSITY then
      T.Band:= BAND_ORANGE
    else
      T.Band:= BAND_RED;
    var Rules: TDictionary<string, Integer>;
    if not FRules.TryGetValue(K, Rules) then Rules:= nil;
    T.TopRules:= TopRulesText(Rules);
    FTiles[K]:= T;
  end;
end;

procedure TFindingsMap.RankAndCap;
begin
  var Delta:= FMode = MODE_DELTA;
  TArray.Sort<TFmTile>(FTiles, TComparer<TFmTile>.Construct(
    function(const pA, pB: TFmTile): Integer
    begin
      Result:= 0;
      if Delta then
      begin
        Result:= CompareValue(pB.NewCount, pA.NewCount);
        if Result = 0 then
          Result:= CompareValue(pB.FixedCount, pA.FixedCount);
      end;
      if Result = 0 then
        Result:= CompareValue(pB.Findings, pA.Findings);
      if Result = 0 then
        Result:= CompareValue(pB.Size, pA.Size);
      if Result = 0 then
        Result:= CompareText(pA.Row.Name, pB.Row.Name);
    end));
end;

procedure TFindingsMap.WriteCsv;
begin
  var Csv:= TStringBuilder.Create;
  try
    Csv.AppendLine(CSV_HEADER);
    for var T in FTiles do
      Csv.AppendLine(Format('%s,%d,%d,%d,%d,%d,%d,%s,%s,%d,%d,%s,%s', [CsvText(T.Row.Name), T.Row.Lines, T.Findings,
        T.Errors, T.Warnings, T.Infos, T.Hints, Format('%.2f', [T.Density], TFormatSettings.Invariant), T.Worst,
        T.NewCount, T.FixedCount, T.Band, CsvText(T.TopRules)]));
    TDirectory.CreateDirectory(FOutDir);
    TFile.WriteAllText(TPath.Combine(FOutDir, CSV_NAME), Csv.ToString, TEncoding.UTF8);
  finally
    Csv.Free;
  end;
end;

function TFindingsMap.BuildDot: string;
begin
  // the frame fills Cap with its own default; ours applies unless --cap was given
  var Cap:= if FArgs.Command.Has('Cap') and (FArgs.Cap > 0) then FArgs.Cap else DEFAULT_CAP;
  var Drawn:= Copy(FTiles, 0, Min(Cap, Length(FTiles)));
  FHidden:= Length(FTiles) - Length(Drawn);
  if Length(Drawn) > 0 then
    Slice(Drawn, 0, High(Drawn), 0, 0, CANVAS_W, CANVAS_H);
  var Legend:= if FMode = MODE_DELTA then 'red: new findings  green: only fixed  grey: unchanged'
    else if FMode = MODE_SEVERITY then 'worst severity -- red: error  orange: warning  yellow: info/hint  green: none'
    else 'findings per 100 lines -- red: 5+  orange: 1-5  yellow: below 1  green: none';
  var Notes:= Format('%s  |  findings: %s', [Legend, FSource]);
  if FOutside > 0 then
    Notes:= Notes + Format('  |  %d finding(s) in files this index does not hold', [FOutside]);
  if FHidden > 0 then
    Notes:= Notes + Format('  |  %d more unit(s) not drawn (--cap %d); all are in %s', [FHidden, Cap, CSV_NAME]);
  var Sb:= TStringBuilder.Create;
  try
    Sb.AppendLine('digraph findings_map {');
    Sb.AppendLine('  layout=neato; bgcolor="transparent"; overlap=true; labelloc=b;');
    Sb.AppendLine('  label="' + XmlText(Notes) + '"; fontname="Consolas"; fontsize=11; fontcolor="' + NOTE_INK + '";');
    Sb.AppendLine('  node [shape=box, style=filled, fixedsize=true, fontname="Consolas", fontsize=10];');
    for var K:= 0 to High(Drawn) do
    begin
      var T:= Drawn[K];
      var Counts:= if FMode = MODE_DELTA then Format('+%d new  -%d fixed', [T.NewCount, T.FixedCount])
        else Format('%d findings  %.1f/100', [T.Findings, T.Density], TFormatSettings.Invariant);
      var Url:= '';
      if T.Row.FilePath <> '' then
      begin
        Inc(FExpected);
        Url:= Format(', URL="%s"', [RowHref(T.Row.FilePath, T.Row.Line)]);
      end;
      Sb.AppendLine(Format('  u%d [label="%s\n%s", fillcolor="%s", width=%s, height=%s, pos="%s,%s!", ' +
        'tooltip="%s: %d lines, %d findings (%d error, %d warning, %d info, %d hint), %d new, %d fixed%s"%s];',
        [K, XmlText(T.Row.Name), Counts, FillOf(T.Band), Num(Max(T.W - GAP, GAP)), Num(Max(T.H - GAP, GAP)),
         Num(T.X + T.W / HALF), Num(CANVAS_H - T.Y - T.H / HALF), XmlText(T.Row.Name), T.Row.Lines, T.Findings,
         T.Errors, T.Warnings, T.Infos, T.Hints, T.NewCount, T.FixedCount,
         XmlText(if T.TopRules <> '' then ' -- ' + T.TopRules else ''), Url]));
    end;
    Sb.AppendLine('}');
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

function TFindingsMap.Run: TChartResult;
begin
  FMode:= FArgs.Command.Get('Mode').ToLowerInvariant;
  if FMode = '' then
    FMode:= MODE_DENSITY;
  if (FMode <> MODE_DENSITY) and (FMode <> MODE_SEVERITY) then
    raise EChartsQuestion.CreateFmt('findings-map: --mode "%s" is not one of density, severity ' +
      '(the delta mode is --to <old lint-all.json>)', [FMode]);
  var OldPath:= FArgs.Command.Get('To');
  if OldPath <> '' then
    FMode:= MODE_DELTA;
  LoadUnits;
  if FTiles = nil then
    raise EChartsQuestion.Create('findings-map: this index holds no unit to draw.');
  var Doc: TJSONArray;
  if (FArgs.Target = '') or SameText(FArgs.Target, TARGET_PROJECT) then
  begin
    FSource:= 'lint-all run now';
    Doc:= RunLintAll;
  end
  else
  begin
    FSource:= ExtractFileName(FArgs.Target);
    Doc:= ReadDocument(FArgs.Target);
  end;
  try
    Count(Doc, FNow, True);
  finally
    Doc.Free;
  end;
  if OldPath <> '' then
  begin
    var OldDoc:= ReadDocument(OldPath);
    try
      Count(OldDoc, FOld, False);
    finally
      OldDoc.Free;
    end;
    Delta;
    FSource:= FSource + ' vs ' + ExtractFileName(OldPath);
  end;
  Classify;
  RankAndCap;
  WriteCsv;
  var WithFindings:= 0;
  var NewTotal:= 0;
  var FixedTotal:= 0;
  var UnitsWithNew:= 0;
  for var T in FTiles do
  begin
    if T.Findings > 0 then Inc(WithFindings);
    if T.NewCount > 0 then Inc(UnitsWithNew);
    Inc(NewTotal, T.NewCount);
    Inc(FixedTotal, T.FixedCount);
  end;
  var Msgs: TArray<string>;
  Result.Layout:= DotLayout(FArgs.Dot, BuildDot, FOutDir, BASE_NAME, Msgs);
  Result.LeftCount:= Length(FTiles) - FHidden;
  Result.RightCount:= if FMode = MODE_DELTA then UnitsWithNew else WithFindings;
  Result.ClickTargets:= Result.Layout.Anchors;
  Result.AllClickable:= Result.Layout.Anchors >= FExpected;
  Result.Fields:= [TMetaField.Str('Mode', FMode), TMetaField.Str('Source', FSource),
    TMetaField.Int('Units', Length(FTiles)), TMetaField.Int('WithFindings', WithFindings),
    TMetaField.Int('Findings', FFindings), TMetaField.Int('OutsideIndex', FOutside),
    TMetaField.Int('NewFindings', NewTotal), TMetaField.Int('FixedFindings', FixedTotal),
    TMetaField.Int('UnitsWithNew', UnitsWithNew), TMetaField.Int('Hidden', FHidden),
    TMetaField.Int('ClickTargets', Result.Layout.Anchors), TMetaField.Int('Expected', FExpected),
    TMetaField.Bool('AllClickable', Result.AllClickable)];
end;

/// <summary>Answers `findings-map`: a treemap of the units by size, coloured by the lint findings in them.</summary>
/// <param name="pArgs">The question arguments: Target = `project` (lint now) or a lint-all --json file; Cap bounds
/// the units drawn (default 60); Command Mode = density (default) or severity; Command To = an older lint-all --json
/// file (delta mode).</param>
/// <param name="pOutDir">Where the dot / svg / plain / png / pdf files and findings_map.csv are written.</param>
/// <returns>The chart result: LeftCount = units drawn, RightCount = units with findings (delta: with new findings).</returns>
/// <exception cref="EChartsQuestion">An unknown --mode, a findings file that cannot be read or is not a lint-all
/// --json array, a lint-all run that fails, or an index with no unit.</exception>
/// <exception cref="EMetricsError">The index cannot be read as a metrics source.</exception>
/// <remarks>Reads the index read-only; `--target project` starts one lint-all child process on the same index.
/// Meta fields: Mode, Source, Units, WithFindings, Findings, OutsideIndex, NewFindings, FixedFindings, UnitsWithNew,
/// Hidden, ClickTargets, Expected, AllClickable.</remarks>
function Emit(const pArgs: TQuestionArgs; const pOutDir: string): TChartResult;
begin
  var Map:= TFindingsMap.Create(pArgs, pOutDir);
  try
    Result:= Map.Run;
  finally
    Map.Free;
  end;
end;

initialization
  RegisterChartQuestion(FINDINGS_MAP_ID, Emit);

end.
