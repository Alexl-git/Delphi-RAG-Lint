unit DRagLint.Charts.Q.KnowledgeMap;

{ drag-lint 2.9 -- lane KNOWMAP29: the chart question `knowledge-map` (`ask knowledge-map`): units at risk because few people have changed
  them. A text question: the answer is the text of DRagLint.Report.KnowledgeText; knowledge_map.html and knowledge_map.json beside it hold
  the whole map.
  The chart shows how many people changed each of the most used units and NO name: facts.json is made from the chart, and --describe sends
  it to a model.
  Arguments: --since, --if-leaves, --no-names, --cap (units per list and in the chart). The target is ignored.
  Counts: LeftCount = units on the map, RightCount = units with a single owner. }

interface

uses
  DRagLint.Charts.ReportHeader, DRagLint.Report.Knowledge;

const
  /// <summary>The registered question id.</summary>
  KNOWLEDGE_MAP_ID = 'knowledge-map';
  /// <summary>The argument --if-leaves.</summary>
  ARG_IF_LEAVES = 'IfLeaves';
  /// <summary>The argument --no-names; it is given or not and has no value.</summary>
  ARG_NO_NAMES = 'NoNames';

/// <summary>Makes the map for the arguments of a question.</summary>
/// <param name="pDbPath">The index, full path.</param>
/// <param name="pCommand">Since, IfLeaves and NoNames are read.</param>
/// <returns>The map.</returns>
/// <exception cref="EChartsQuestion">The map cannot be made; the message says why and with NoNames holds no name.</exception>
function KnowledgeOf(const pDbPath: string; const pCommand: TReportCommand): TKnowledgeReport;

implementation

uses
  System.SysUtils, System.IOUtils, System.Math, DRagLint.Explorer.Types, DRagLint.Charts.Question, DRagLint.Charts.Text, DRagLint.Charts.Dot, DRagLint.Charts.Tools,
  DRagLint.Charts.Adapter.Grid, DRagLint.Report.ChangeHistory, DRagLint.Report.KnowledgeText, DRagLint.Report.KnowledgeHtml;

const
  BASE_NAME = 'knowledge_map';
  COLUMNS: TArray<string> = ['used by', 'people', 'single owner', 'last change'];
  { one person, two, three or more; the number stands in the cell too }
  PEOPLE_FILLS: array[1..3] of string = ('#FFD9D2', '#FFF0C2', '#D9F2DD');

function KnowledgeOf(const pDbPath: string; const pCommand: TReportCommand): TKnowledgeReport;
begin
  var Options:= Default(TKnowledgeOptions);
  Options.DbPath:= pDbPath;
  Options.Since:= pCommand.Get('Since');
  Options.IfLeaves:= pCommand.Get(ARG_IF_LEAVES);
  Options.NoNames:= pCommand.Has(ARG_NO_NAMES);
  var Refusal: string;
  try
    Exit(BuildKnowledge(Options));
  except
    on E: EKnowledge do
      Refusal:= E.Message;
    on E: EExplorerNoUnits do
      Refusal:= E.Message;
  end;
  raise EChartsQuestion.Create(KNOWLEDGE_MAP_ID + ': ' + Refusal);
end;

function ChartText(const pReport: TKnowledgeReport; pShown: Integer): string;
begin
  var Rows: TArray<TGridRow>:= nil;
  for var I:= 0 to pShown - 1 do
  begin
    var U:= pReport.Units[I];
    var People:= Length(U.People);
    var Row:= Default(TGridRow);
    Row.Caption:= U.Name;
    { a full path can hold the name of a person }
    if not pReport.Options.NoNames then
      Row.Href:= RowHref(U.Path, U.Line);
    SetLength(Row.Cells, Length(COLUMNS));
    Row.Cells[0].Text:= IntToStr(U.UsedBy);
    Row.Cells[1].Text:= IntToStr(People);
    if People > 0 then
    begin
      Row.Cells[1].Fill:= PEOPLE_FILLS[Min(People, High(PEOPLE_FILLS))];
      Row.Cells[1].Tip:= Format('%s: changed by %d in %d commit(s)', [U.Name, People, U.Commits]);
      Row.Cells[3].Text:= UnixDay(U.Last);
    end;
    Row.Cells[2].Text:= if U.SingleOwner then 'yes' else '';
    Rows:= Rows + [Row];
  end;
  var More:= Length(pReport.Units) - pShown;
  Result:= GridDot(BASE_NAME, 'unit', COLUMNS, Rows, if More > 0 then Format('%d more unit(s) not drawn (--cap %d); %s.json has every unit', [More, pShown, BASE_NAME]) else '');
end;

{ UTF-8 without a mark: a name can hold every letter }
procedure WriteUtf8(const pFile, pText: string);
begin
  TFile.WriteAllBytes(pFile, TEncoding.UTF8.GetBytes(pText));
end;

{ a message of Graphviz names files; an answer without names holds no folder }
function ShownError(const pReport: TKnowledgeReport; const pMessage: string): string;
begin
  Result:= if pReport.Options.NoNames then 'Graphviz could not draw it; ask without --no-names to see the reason' else pMessage;
end;

function Emit(const pArgs: TQuestionArgs; const pOutDir: string): TChartResult;
begin
  Result:= Default(TChartResult);
  var Report:= KnowledgeOf(pArgs.GuardedDb, pArgs.Command);
  for var Old in TDirectory.GetFiles(pOutDir, 'graph.*') do
    TFile.Delete(Old); { an earlier picture must not stand beside this text when the chart cannot be drawn }
  WriteUtf8(TPath.Combine(pOutDir, BASE_NAME + '.json'), KnowledgeJson(Report));
  WriteUtf8(TPath.Combine(pOutDir, BASE_NAME + '.html'), KnowledgeHtml(Report));
  Result.TracePath:= TPath.Combine(pOutDir, BASE_NAME + '.txt');
  WriteUtf8(Result.TracePath, KnowledgeText(Report, pArgs.Cap));
  var Shown:= Min(Length(Report.Units), if pArgs.Cap > 0 then pArgs.Cap else DEFAULT_CAP);
  try
    var Msgs: TArray<string>;
    Result.Layout:= DotLayout(pArgs.Dot, ChartText(Report, Shown), pOutDir, BASE_NAME, Msgs);
    if Result.Layout.Svg = '' then
      Result.ChartError:= pArgs.DotMissing;
  except
    on E: EChartsTool do
      Result.ChartError:= ShownError(Report, E.Message); { the text is the answer; the chart is an extra }
    on E: EChartsDot do
      Result.ChartError:= ShownError(Report, E.Message);
  end;
  Result.LeftCount:= Length(Report.Units);
  Result.RightCount:= Length(Report.SingleOwners);
  Result.ClickTargets:= Result.Layout.Anchors;
  Result.AllClickable:= Result.Layout.Anchors >= Shown;
  if not Report.Options.NoNames then
    for var U in Report.Units do
    begin
      var Anchor: TAnchorPath;
      Anchor.Leaf:= ExtractFileName(U.Path);
      Anchor.Path:= U.Path;
      Result.AnchorPaths:= Result.AnchorPaths + [Anchor];
    end;
  Result.Fields:= [TMetaField.Str('ChartError', Result.ChartError), TMetaField.Int('Units', Result.LeftCount), TMetaField.Int('SingleOwner', Result.RightCount),
    TMetaField.Int('Commits', Report.Commits), TMetaField.Int('Excluded', Report.LeftOutCommits), TMetaField.Int('Renames', Report.Renames),
    TMetaField.Str('Vcs', Report.Tools)];
end;

initialization
  RegisterChartQuestion(KNOWLEDGE_MAP_ID, Emit);

end.
