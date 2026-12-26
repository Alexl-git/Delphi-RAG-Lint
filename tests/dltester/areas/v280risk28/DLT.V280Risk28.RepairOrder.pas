unit DLT.V280Risk28.RepairOrder;

/// <summary>`metrics --repair-order` on a small repository made here, once with git and once with hg: where to start with the findings.</summary>
/// <remarks>Category v280risk28. The findings come from a document written by the test, so every number can be worked out by hand:
/// UHot has 2 warnings of 2 rules, 3 users and 4 commits (one old, three in the last month); UOld has 40 infos of one rule and one old commit.
/// "Most findings first" puts UOld first; the repair order puts UHot first. Needs git and hg on PATH.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The report as text, JSON and page, with and without a history.</summary>
  [TestFixture]
  [Category('v280risk28')]
  TDLV280RepairOrderTest = class
  private
    FFx: TC4Fx;
    FDbs: array[0..2] of string;
    function Report(pDb: Integer; const pMore: array of string): TJSONObject;
    function Text(pDb: Integer; const pMore: array of string): string;
    class function Item(pDoc: TJSONObject; const pList, pName: string): TJSONObject;
    class function Num(pItem: TJSONObject; const pPath: string): Double;
    procedure MakeProject(const pFolder, pTool: string);
    procedure WriteFindings;
  public
    [SetupFixture] procedure SetupFixture;
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The unit that is changed and used comes before the unit with the most findings; the JSON says both places.</summary>
    [Test] [TestCase('git', '0')] [TestCase('hg', '1')]
    procedure Order_ChangedAndUsedCodeFirst(pDb: Integer);
    /// <summary>Each factor is the number the formula gives, and names its commits and findings.</summary>
    [Test] [TestCase('git', '0')] [TestCase('hg', '1')]
    procedure Numbers_CanBeTraced(pDb: Integer);
    /// <summary>A commit over 40 files is left out and counted.</summary>
    [Test] [TestCase('git', '0')] [TestCase('hg', '1')]
    procedure History_MechanicalCommitIsLeftOut(pDb: Integer);
    /// <summary>--since reads only the later commits.</summary>
    [Test] [TestCase('git', '0')] [TestCase('hg', '1')]
    procedure History_Since(pDb: Integer);
    /// <summary>Without a repository the report says so and orders by the rest.</summary>
    [Test] procedure History_None;
    /// <summary>--sort takes one column instead of the priority and says so.</summary>
    [Test] procedure Order_BySortColumn;
    /// <summary>The same input gives the same bytes.</summary>
    [Test] procedure Order_IsStable;
    /// <summary>No name and no address of an author in any form of the answer.</summary>
    [Test] [TestCase('git', '0')] [TestCase('hg', '1')]
    procedure Output_NamesNoAuthor(pDb: Integer);
    /// <summary>The text holds the formula, one line "why" per entry and the commands for the next step.</summary>
    [Test] procedure Text_FormulaWhyAndNextStep;
    /// <summary>A routine is ranked by the findings in its own lines.</summary>
    [Test] procedure Routines_ByTheirOwnFindings;
    /// <summary>A routine a test reaches has T = 0, for one without a link to a test T is not known.</summary>
    [Test] procedure Tests_ThatReachARoutine;
    /// <summary>The weights come from the config; a key or value it does not know stops the run.</summary>
    [Test] procedure Config_Weights;
    /// <summary>A finding with a certain automatic fix weighs half.</summary>
    [Test] procedure Findings_CertainFixWeighsLess;
    /// <summary>The page has no external link, follows light and dark, and links to the source.</summary>
    [Test] procedure Page_StandsAlone;
    /// <summary>Without --findings the engine runs lint-all itself, and leaves out what exclude_paths leaves out.</summary>
    [Test] procedure Findings_FromLintAll;
    /// <summary>That run is announced on stderr, with the way to reuse saved findings, and shows the progress of lint-all;
    /// stdout stays one JSON document. With --findings nothing is announced.</summary>
    [Test] procedure LintAllRun_SaysSoAndShowsProgress;
    /// <summary>Flags that do not fit together are refused with exit 2.</summary>
    [Test] procedure Usage_Refusals;
    /// <summary>The MCP tool gives the same document.</summary>
    [Test] procedure Mcp_Tool;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.Math,
  System.StrUtils,
  System.SysUtils,
  Winapi.Windows,
  DLT.Process,
  DLT.T4f.Common,
  DLT.T4fs2.Common;

const
  TOOL_MS = 120000;
  GIT_DB = 0;
  NO_VCS_DB = 2;
  TOLERANCE = 0.002;
  BULK_FILES = 45;
  OLD_FINDINGS = 40;
  AUTHOR = 'Zebulon Quux';
  MAIL = 'zq@example.invalid';
  FINDINGS = 'findings.json';
  FOLDERS: array[0..2] of string = ('g', 'h', 'n');
  TOOLS: array[0..2] of string = ('git', 'hg', '');

function RunTool(const pDir, pTool: string; const pArgs: array of string): string;
begin
  var R:= TDLProcess.Run(pTool + '.exe', pArgs, pDir, TOOL_MS);
  if R.ExitCode <> 0 then
    raise EInvalidOpException.Create(pTool + ' failed in ' + pDir + ': ' + R.Both);
  Result:= R.StdOut.Trim;
end;

procedure Commit(const pDir, pTool, pDay: string);
begin
  if pTool = 'git' then
  begin
    RunTool(pDir, 'git', ['add', '-A', '--', '.']);
    Winapi.Windows.SetEnvironmentVariable('GIT_AUTHOR_DATE', PChar(pDay + 'T12:00:00'));
    Winapi.Windows.SetEnvironmentVariable('GIT_COMMITTER_DATE', PChar(pDay + 'T12:00:00'));
    try
      RunTool(pDir, 'git', ['commit', '-q', '-m', 'change by ' + AUTHOR]);
    finally
      Winapi.Windows.SetEnvironmentVariable('GIT_AUTHOR_DATE', nil);
      Winapi.Windows.SetEnvironmentVariable('GIT_COMMITTER_DATE', nil);
    end;
  end
  else if pTool = 'hg' then
  begin
    RunTool(pDir, 'hg', ['addremove', '-q']);
    RunTool(pDir, 'hg', ['commit', '-q', '-u', AUTHOR + ' <' + MAIL + '>', '-d', pDay + ' 12:00', '-m', 'change by ' + AUTHOR]);
  end;
end;

procedure TDLV280RepairOrderTest.MakeProject(const pFolder, pTool: string);

  procedure Touch(const pUnit, pTag: string);
  begin
    var F:= FFx.P(pFolder + '\' + pUnit + '.pas');
    TFile.WriteAllText(F, TFile.ReadAllText(F, TEncoding.ASCII) + '{ ' + pTag + ' }'#13#10, TEncoding.ASCII);
  end;

begin
  FFx.Put(pFolder + '\UHot.pas', 'unit UHot;'#13#10'interface'#13#10'procedure Work(A: Integer);'#13#10'procedure Rest;'#13#10'implementation'#13#10
    + 'procedure Work(A: Integer);'#13#10'begin'#13#10'  if A > 1 then'#13#10'    Rest;'#13#10'  if A > 2 then'#13#10'    Rest;'#13#10'end;'#13#10
    + 'procedure Rest;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10);
  FFx.Put(pFolder + '\UOld.pas', 'unit UOld;'#13#10'interface'#13#10'procedure Ancient;'#13#10'implementation'#13#10
    + 'procedure Ancient;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10);
  FFx.Put(pFolder + '\UGood.pas', 'unit UGood;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
  for var I:= 1 to 3 do
    FFx.Put(Format('%s\UUse%d.pas', [pFolder, I]), Format('unit UUse%d;'#13#10'interface'#13#10'uses UHot;'#13#10'procedure Call%0:d;'#13#10'implementation'#13#10
      + 'procedure Call%0:d;'#13#10'begin'#13#10'  Work(%0:d);'#13#10'end;'#13#10'end.'#13#10, [I]));
  FFx.Put(pFolder + '\UTests.pas', 'unit UTests;'#13#10'interface'#13#10'type'#13#10'  TWorkTest = class'#13#10'    [Test] procedure CallsIt;'#13#10'  end;'#13#10
    + 'implementation'#13#10'uses UUse1;'#13#10'procedure TWorkTest.CallsIt;'#13#10'begin'#13#10'  Call1;'#13#10'end;'#13#10'end.'#13#10);
  if pTool = '' then
    Exit;
  var Dir:= FFx.P(pFolder);
  if pTool = 'git' then
  begin
    RunTool(Dir, 'git', ['init', '-q']);
    RunTool(Dir, 'git', ['config', 'user.name', AUTHOR]);
    RunTool(Dir, 'git', ['config', 'user.email', MAIL]);
    RunTool(Dir, 'git', ['config', 'core.autocrlf', 'false']);
    RunTool(Dir, 'git', ['config', 'commit.gpgsign', 'false']);
  end
  else
    RunTool(Dir, 'hg', ['init']);
  Commit(Dir, pTool, '2026-01-01');
  { a formatter run: more files than a change of one thing touches }
  for var I:= 1 to BULK_FILES do
    FFx.Put(Format('%s\bulk\f%.2d.txt', [pFolder, I]), 'x'#13#10);
  Touch('UOld', 'bulk');
  Commit(Dir, pTool, '2026-05-01');
  Touch('UHot', 'c2');
  Commit(Dir, pTool, '2026-06-01');
  Touch('UHot', 'c3');
  Commit(Dir, pTool, '2026-06-15');
  Touch('UHot', 'c4');
  Commit(Dir, pTool, '2026-06-30');
end;

{ One document for the three projects: the paths are of the first; the other two match by file name. }
procedure TDLV280RepairOrderTest.WriteFindings;
var
  Rows: TArray<string>;

  procedure Add(const pRule, pSeverity, pUnit: string; pLine: Integer);
  begin
    Rows:= Rows + [Format('{"rule":"%s","severity":"%s","file_path":"%s","start_line":%d,"message":"%s at %d"}',
      [pRule, pSeverity, FFx.P('g\' + pUnit + '.pas').Replace('\', '\\'), pLine, pRule, pLine])];
  end;

begin
  Rows:= nil;
  Add('made-up-one', 'warning', 'UHot', 8);
  Add('made-up-two', 'warning', 'UHot', 14);
  for var I:= 1 to OLD_FINDINGS do
    Add('made-up-three', 'info', 'UOld', 6);
  Add('made-up-one', 'warning', 'NotInTheIndex', 1);
  FFx.Put(FINDINGS, '[' + string.Join(',', Rows) + ']');
end;

procedure TDLV280RepairOrderTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v280risk28');
  FFx.OutOnly:= True;
  for var I:= 0 to High(FOLDERS) do
  begin
    MakeProject(FOLDERS[I], TOOLS[I]);
    FDbs[I]:= FFx.P(FOLDERS[I] + '.sqlite');
    FFx.Index(FFx.P(FOLDERS[I]), FDbs[I]);
  end;
  WriteFindings;
end;

procedure TDLV280RepairOrderTest.TearDownFixture;
begin
  FFx.Free;
end;

function TDLV280RepairOrderTest.Text(pDb: Integer; const pMore: array of string): string;
begin
  var Args: TArray<string>:= ['metrics', '--repair-order', '--db', FDbs[pDb]];
  if not MatchStr('--findings', pMore) then
    Args:= Args + ['--findings', FFx.P(FINDINGS)];
  for var A in pMore do
    Args:= Args + [A];
  var R:= FFx.Run(Args);
  Assert.AreEqual(0, R.Code, R.Out);
  Result:= R.Out;
end;

function TDLV280RepairOrderTest.Report(pDb: Integer; const pMore: array of string): TJSONObject;
begin
  var Args: TArray<string>:= ['--json'];
  for var A in pMore do
    Args:= Args + [A];
  var Answer:= Text(pDb, Args);
  var Value:= TJSONObject.ParseJSONValue(Answer);
  Assert.IsTrue(Value is TJSONObject, 'one JSON object: ' + Copy(Answer, 1, 400));
  Result:= TJSONObject(Value);
end;

class function TDLV280RepairOrderTest.Item(pDoc: TJSONObject; const pList, pName: string): TJSONObject;
begin
  Result:= nil;
  for var V in pDoc.GetValue<TJSONArray>(pList) do
    if SameText(V.GetValue<string>('name', ''), pName) then
      Exit(TJSONObject(V));
  Assert.Fail(pName + ' is not in ' + pList + ': ' + Copy(pDoc.ToJSON, 1, 600));
end;

class function TDLV280RepairOrderTest.Num(pItem: TJSONObject; const pPath: string): Double;
begin
  Result:= pItem.GetValue<Double>(pPath, NaN);
end;

procedure TDLV280RepairOrderTest.Order_ChangedAndUsedCodeFirst(pDb: Integer);
begin
  var Doc:= Report(pDb, []);
  try
    Assert.AreEqual('repair-order/1', Doc.GetValue<string>('schema', ''));
    var Units:= Doc.GetValue<TJSONArray>('units');
    Assert.AreEqual(2, Integer(Units.Count), 'a unit without a finding is not listed');
    Assert.AreEqual('UHot', Units.Items[0].GetValue<string>('name'));
    Assert.AreEqual('UOld', Units.Items[1].GetValue<string>('name'));
    Assert.AreEqual(2, Units.Items[0].GetValue<Integer>('place_by_count'), 'most findings first would start with UOld');
    Assert.AreEqual(1, Units.Items[1].GetValue<Integer>('place_by_count'));
    Assert.AreEqual(1, Doc.GetValue<Integer>('findings_outside_index'));
  finally
    Doc.Free;
  end;
end;

procedure TDLV280RepairOrderTest.Numbers_CanBeTraced(pDb: Integer);
begin
  var Doc:= Report(pDb, []);
  try
    var Hot:= Item(Doc, 'units', 'UHot');
    { ages 180, 29, 15 and 0 days before the newest commit, half-life 90 days: 0.25 + 0.80 + 0.89 + 1 = 2.94; 2.94 / (2.94 + 10) }
    Assert.AreEqual(0.227, Num(Hot, 'factors.change'), TOLERANCE);
    Assert.AreEqual(3 / 13, Num(Hot, 'factors.callers'), TOLERANCE, '3 units use it');
    Assert.AreEqual(3 / 23, Num(Hot, 'factors.complexity'), TOLERANCE, 'Work has cyclomatic 3');
    Assert.AreEqual(6.0, Num(Hot, 'factors.findings'), TOLERANCE, 'two rules, one warning each');
    Assert.AreEqual(0.25 / 10.25, Num(Item(Doc, 'units', 'UOld'), 'factors.change'), TOLERANCE, 'the commit over 40 files does not count');
    Assert.AreEqual(Sqrt(OLD_FINDINGS), Num(Item(Doc, 'units', 'UOld'), 'factors.findings'), TOLERANCE, '40 of one rule count for the root of 40');
    Assert.AreEqual(Num(Hot, 'factors.findings') * (1 + 2 * Num(Hot, 'factors.change') + Num(Hot, 'factors.callers') + Num(Hot, 'factors.complexity')
      { T is not known: left out }), Num(Hot, 'priority'), 0.02, 'the printed formula gives the printed number');

    var Commits:= Hot.GetValue<TJSONArray>('commits');
    Assert.AreEqual(4, Integer(Commits.Count));
    Assert.AreEqual('2026-06-30', Commits.Items[0].GetValue<string>('date'));
    var Id:= Commits.Items[0].GetValue<string>('id');
    var Dir:= FFx.P(FOLDERS[pDb]);
    var Head:= if TOOLS[pDb] = 'git' then RunTool(Dir, 'git', ['rev-parse', 'HEAD']) else RunTool(Dir, 'hg', ['log', '-r', '.', '--template', '{node}']);
    Assert.AreEqual(Head, Id, 'the commit can be looked up');
    var Found:= Hot.GetValue<TJSONArray>('findings');
    Assert.AreEqual(2, Integer(Found.Count));
    Assert.AreEqual('made-up-one', Found.Items[0].GetValue<string>('rule'));
    Assert.AreEqual(8, Found.Items[0].GetValue<Integer>('line'));
  finally
    Doc.Free;
  end;
end;

procedure TDLV280RepairOrderTest.History_MechanicalCommitIsLeftOut(pDb: Integer);
begin
  var Doc:= Report(pDb, []);
  try
    Assert.AreEqual('read', Doc.GetValue<string>('history.state'));
    Assert.AreEqual(4, Doc.GetValue<Integer>('history.commits'));
    Assert.AreEqual(1, Doc.GetValue<Integer>('history.left_out'));
    Assert.AreEqual(TOOLS[pDb], Doc.GetValue<string>('history.tools'));
  finally
    Doc.Free;
  end;
end;

procedure TDLV280RepairOrderTest.History_Since(pDb: Integer);
begin
  var Doc:= Report(pDb, ['--since', '2026-06-10']);
  try
    Assert.AreEqual(2, Integer(Item(Doc, 'units', 'UHot').GetValue<TJSONArray>('commits').Count));
    Assert.AreEqual(0.0, Num(Item(Doc, 'units', 'UOld'), 'factors.change'), TOLERANCE);
  finally
    Doc.Free;
  end;
end;

procedure TDLV280RepairOrderTest.History_None;
begin
  { the temp folder of the test must not lie in a repository itself }
  var Doc:= Report(NO_VCS_DB, []);
  try
    Assert.AreEqual('none', Doc.GetValue<string>('history.state'));
    Assert.IsTrue(Item(Doc, 'units', 'UHot').GetValue('factors.change') is not TJSONNumber, 'not known, not 0');
    Assert.AreEqual(3 / 13, Num(Item(Doc, 'units', 'UHot'), 'factors.callers'), TOLERANCE);
  finally
    Doc.Free;
  end;
  Assert.Contains(Text(NO_VCS_DB, []), 'history: none');
end;

procedure TDLV280RepairOrderTest.Order_BySortColumn;

  function First(const pColumn: string): string;
  begin
    var Doc:= Report(GIT_DB, ['--sort', pColumn]);
    try
      Assert.AreEqual(pColumn, Doc.GetValue<string>('sort'));
      Result:= Doc.GetValue<TJSONArray>('units').Items[0].GetValue<string>('name');
    finally
      Doc.Free;
    end;
  end;

begin
  Assert.AreEqual('UHot', First('priority'));
  Assert.AreEqual('UOld', First('count'));
  Assert.AreEqual('UOld', First('findings'), 'root of 40 > 6');
  Assert.AreEqual('UHot', First('change'));
  Assert.Contains(Text(GIT_DB, ['--sort', 'count']), 'sorted by count');
  var Bad:= TDLProcess.Run(TS2.Exe, ['metrics', '--repair-order', '--db', FDbs[GIT_DB], '--findings', FFx.P(FINDINGS), '--sort', 'color'], FFx.Work, TOOL_MS);
  Assert.AreEqual(2, Bad.ExitCode, Bad.Both);
  Assert.Contains(Bad.Both, 'complexity', 'names the columns there are');
end;

procedure TDLV280RepairOrderTest.Order_IsStable;
begin
  Assert.AreEqual(Text(GIT_DB, ['--json']), Text(GIT_DB, ['--json']));
  Assert.AreEqual(Text(GIT_DB, ['--html']), Text(GIT_DB, ['--html']));
end;

procedure TDLV280RepairOrderTest.Output_NamesNoAuthor(pDb: Integer);
begin
  for var Form in ['--json', '--html', '--quiet-control'] do
  begin
    var Answer:= if Form = '--quiet-control' then Text(pDb, []) else Text(pDb, [Form]);
    Assert.IsFalse(ContainsText(Answer, 'Zebulon') or ContainsText(Answer, MAIL), Form);
  end;
end;

procedure TDLV280RepairOrderTest.Text_FormulaWhyAndNextStep;
begin
  var Answer:= Text(GIT_DB, []);
  Assert.Contains(Answer, 'priority = F x (1 + 2 C + 1 K + 1 S + 0.5 T)');
  Assert.Contains(Answer, 'why: 2 warnings of 2 rules; 4 commits, 3 of them in the last 90 days of the history; 3 units use it');
  Assert.Contains(Answer, 'by number of findings alone: place 2');
  Assert.Contains(Answer, 'next: drag-lint lint ');
  Assert.Contains(Answer, 'For a routine s = the commits its lines come from', 'the text says whose commits a routine has');
end;

procedure TDLV280RepairOrderTest.Routines_ByTheirOwnFindings;
begin
  var Doc:= Report(GIT_DB, []);
  try
    var Work:= Item(Doc, 'routines', 'UHot.Work');
    Assert.AreEqual(3.0, Num(Work, 'factors.findings'), TOLERANCE, 'only the warning in line 8');
    Assert.AreEqual(3 / 13, Num(Work, 'factors.callers'), TOLERANCE, 'called by Call1, Call2 and Call3');
    Assert.AreEqual(3.0, Num(Item(Doc, 'routines', 'UHot.Rest'), 'factors.findings'), TOLERANCE);
  finally
    Doc.Free;
  end;
end;

procedure TDLV280RepairOrderTest.Tests_ThatReachARoutine;
begin
  var Doc:= Report(GIT_DB, []);
  try
    Assert.AreEqual(1, Doc.GetValue<Integer>('tests.methods'));
    Assert.AreEqual(0.0, Num(Item(Doc, 'routines', 'UHot.Work'), 'factors.not_tested'), TOLERANCE, 'CallsIt -> Call1 -> Work');
    Assert.IsTrue(Item(Doc, 'routines', 'UOld.Ancient').FindValue('factors.not_tested') is TJSONNull, 'no link found is not "untested"');
    Assert.Contains(Item(Doc, 'routines', 'UOld.Ancient').GetValue<string>('why'), 'tests not known');
    Assert.IsTrue(Item(Doc, 'units', 'UHot').FindValue('factors.not_tested') is TJSONNull, 'a unit needs measured coverage');
    Assert.Contains(Item(Doc, 'units', 'UHot').GetValue<string>('why'), 'a test reaches 2 of its routines', 'Work, and Rest that Work calls');
  finally
    Doc.Free;
  end;
end;

procedure TDLV280RepairOrderTest.Config_Weights;
begin
  FFx.Put('flat.json', '{"repair_order":{"weights":{"change":0,"callers":0,"complexity":0,"not_tested":0}}}');
  var Doc:= Report(GIT_DB, ['--config', FFx.P('flat.json')]);
  try
    Assert.AreEqual('UOld', Doc.GetValue<TJSONArray>('units').Items[0].GetValue<string>('name'), 'the findings alone');
    Assert.AreEqual(0.0, Doc.GetValue<Double>('formula.weights.change'), TOLERANCE, 'the weights in use are in the answer');
  finally
    Doc.Free;
  end;
  for var Bad in ['{"repair_order":{"weigths":{}}}', '{"repair_order":{"weights":{"change":"much"}}}', '{"repair_order":{"half_life_days":0}}'] do
  begin
    FFx.Put('bad.json', Bad);
    var R:= TDLProcess.Run(TS2.Exe, ['metrics', '--repair-order', '--db', FDbs[GIT_DB], '--findings', FFx.P(FINDINGS), '--config', FFx.P('bad.json')], FFx.Work, TOOL_MS);
    Assert.AreEqual(2, R.ExitCode, Bad);
    Assert.Contains(R.Both, 'repair_order', Bad);
  end;
end;

procedure TDLV280RepairOrderTest.Findings_CertainFixWeighsLess;
begin
  FFx.Put('fix.json', Format('[{"rule":"empty-finally","severity":"warning","file_path":"%s","start_line":8,"message":"m"}]',
    [FFx.P('g\UHot.pas').Replace('\', '\\')]));
  var Doc:= Report(GIT_DB, ['--findings', FFx.P('fix.json')]);
  try
    Assert.AreEqual(1.5, Num(Item(Doc, 'units', 'UHot'), 'factors.findings'), TOLERANCE);
  finally
    Doc.Free;
  end;
end;

procedure TDLV280RepairOrderTest.Page_StandsAlone;
begin
  var Page:= FFx.P('order.html');
  Text(GIT_DB, ['--html', '--output', Page]);
  var Html:= TFile.ReadAllText(Page, TEncoding.UTF8);
  Assert.IsFalse(Html.Contains('http://') or Html.Contains('https://'), 'no external link');
  Assert.Contains(Html, 'prefers-color-scheme:dark');
  Assert.Contains(Html, 'draglint://');
  Assert.Contains(Html, 'priority = F');
  Assert.Contains(Html, 'made-up-one at 8');
  Text(GIT_DB, ['--html', '--top', '1', '--output', Page]);
  Html:= TFile.ReadAllText(Page, TEncoding.UTF8);
  Assert.Contains(Html, '<table class="sort">');
  Assert.Contains(Html, '<td>UHot</td>');
  Assert.Contains(Html, '<td>UOld</td>', 'the table holds every unit, --top cuts the entries only');
end;

procedure TDLV280RepairOrderTest.Findings_FromLintAll;
begin
  FFx.Put('l\UBad.pas', 'unit UBad;'#13#10'interface'#13#10'procedure P;'#13#10'implementation'#13#10'procedure P;'#13#10'begin'#13#10
    + '  try'#13#10'    P;'#13#10'  except'#13#10'  end;'#13#10'end;'#13#10'end.'#13#10);
  FFx.Put('l\gen\UGen.pas', FFx.Text('l\UBad.pas').Replace('UBad', 'UGen'));
  FFx.Put('l\drag-lint-lint.json', '{"exclude_paths":["*\\gen\\*"]}');
  var Db:= FFx.P('l\l.sqlite');
  FFx.Index(FFx.P('l'), Db);
  { the engine starts itself for lint-all, so this needs the program, not the tester that holds the engine }
  var R:= TDLProcess.Run(TS2.Exe, ['metrics', '--repair-order', '--db', Db, '--json'], FFx.Work, TOOL_MS);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  Assert.Contains(R.Both, '"UBad"');
  Assert.IsFalse(R.Both.Contains('UGen'), 'exclude_paths holds for the report too');
end;

procedure TDLV280RepairOrderTest.LintAllRun_SaysSoAndShowsProgress;
begin
  var R:= TDLProcess.Run(TS2.Exe, ['metrics', '--repair-order', '--db', FDbs[NO_VCS_DB], '--json'], FFx.Work, TOOL_MS);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  Assert.StartsWith('metrics --repair-order: no --findings file, so a complete lint-all runs first', R.StdErr.TrimLeft);
  Assert.Contains(R.StdErr, '--json > findings.json, then add --findings findings.json');
  Assert.IsMatch('lint-all: \[1/\d+\] \d+% \w+\.pas', R.StdErr, 'the first file');
  Assert.IsMatch('lint-all: \d+% ', R.StdErr, 'the checks behind the file scan');
  var Doc:= TJSONObject.ParseJSONValue(R.StdOut);
  try
    Assert.IsTrue(Doc is TJSONObject, 'stdout is one JSON document');
    Assert.IsFalse(R.StdOut.Contains('lint-all: ['), 'no progress line in the document');
  finally
    Doc.Free;
  end;
  R:= TDLProcess.Run(TS2.Exe, ['metrics', '--repair-order', '--db', FDbs[NO_VCS_DB], '--json', '--findings', FFx.P(FINDINGS)], FFx.Work, TOOL_MS);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  Assert.AreEqual('', R.StdErr.Trim, 'nothing is announced');
end;

procedure TDLV280RepairOrderTest.Usage_Refusals;

  procedure Refused(const pMore: array of string; const pSays: string);
  begin
    var Args: TArray<string>:= ['metrics', '--db', FDbs[GIT_DB]];
    for var A in pMore do
      Args:= Args + [A];
    var R:= TDLProcess.Run(TS2.Exe, Args, FFx.Work, TOOL_MS);
    Assert.AreEqual(2, R.ExitCode, string.Join(' ', Args) + ': ' + R.Both);
    Assert.Contains(R.Both, pSays);
  end;

begin
  Refused(['--html'], '--repair-order');
  Refused(['--repair-order', '--html', '--json'], 'exclude each other');
  Refused(['--repair-order', '--save'], '--save');
  Refused(['--repair-order', '--findings', FFx.P('no-such.json')], 'no such file');
  Refused(['--repair-order', '--findings', FFx.P(FINDINGS), '--since', 'no-such-revision'], 'no-such-revision');
end;

procedure TDLV280RepairOrderTest.Mcp_Tool;
begin
  var R:= TT4fRpc.McpSession(TS2.Exe, FFx.Work, TT4fDb.Guard(FDbs[GIT_DB]), [
    '{"jsonrpc":"2.0","id":0,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"t","version":"1"}}}',
    '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"repair_order","arguments":{"top":1,"findings":"'
      + FFx.P(FINDINGS).Replace('\', '\\') + '"}}}'], [], TOOL_MS);
  var Answer:= R.ResultOf(1);
  Assert.IsTrue(Answer <> nil, 'an answer');
  Assert.Contains(Answer.ToJSON, 'repair-order');
  Assert.Contains(Answer.ToJSON, 'UHot');
  Assert.Contains(Answer.ToJSON, 'place\": 1,');
  Assert.IsFalse(Answer.ToJSON.Contains('place\": 2,'), 'top 1');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV280RepairOrderTest);

end.
