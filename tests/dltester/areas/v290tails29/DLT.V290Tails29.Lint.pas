unit DLT.V290Tails29.Lint;

/// <summary>2.9: the MCP tool lint reports what `lint` reports; `--rule a,b` runs only a and b and reports what each alone reports;
/// `--output` takes the text too; a copy of the index in the same folder changes no finding.</summary>
/// <remarks>Category v290tails29. One small project with reviewed (dl:ok) and unreviewed findings, a settings file and its index.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One project, linted in several ways that must agree.</summary>
  [TestFixture]
  [Category('v290tails29')]
  TDLV290TailsLintTest = class
  private
    FFx: TC4Fx;
    FDb: string;
    function Text(const pArgs: array of string): string;
    function McpLint(const pPath: string; pServed: Boolean): string;
    function RowsOf(const pRuleArgument: string; pWithIndex: Boolean): TArray<string>;
    function CompiledRules(const pRuleArgument: string): Integer;
  public
    [SetupFixture] procedure SetupFixture;
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The rows and the count of the MCP tool are those of `lint` on the same path and index.</summary>
    /// <param name="pPath">A file or folder of the project.</param>
    /// <param name="pServed">With the served index of the project, or with none.</param>
    [Test]
    [TestCase('file, index', 'proj\UMark.pas,True')]
    [TestCase('folder, index', 'proj,True')]
    [TestCase('file, no index', 'proj\UMark.pas,False')]
    [TestCase('folder, no index', 'proj,False')]
    procedure Mcp_IsTheCommandLine(const pPath: string; pServed: Boolean);
    /// <summary>A finding reviewed with dl:ok is not reported by the MCP tool; the same finding without the comment is.</summary>
    [Test] procedure Mcp_ReviewedIsSilent;
    /// <summary>A rule switched off in the settings of the project is off in the MCP tool too.</summary>
    [Test] procedure Mcp_SettingsCount;
    /// <summary>A path that is not there is refused.</summary>
    [Test] procedure Mcp_NoSuchPath;
    /// <summary>`--rule a,b` reports the findings of `--rule a` and `--rule b`.</summary>
    /// <param name="pList">The ids, separated by a plus.</param>
    /// <param name="pWithIndex">With --db or without.</param>
    [Test]
    [TestCase('query rules', 'bare-except+empty-except,False')]
    [TestCase('checker and query', 'unused-local+empty-except+try-except-swallowed,False')]
    [TestCase('off by default', 'commented-out-code+empty-except,False')]
    [TestCase('project rules', 'unused-public-symbol+unused-private-member+empty-except,True')]
    [TestCase('documentation', 'missing-doc+doc-drift,True')]
    [TestCase('late lanes', 'magic-literal+multiple-statements-per-line+identifier-case-mismatch,True')]
    procedure List_IsTheSumOfItsRules(const pList: string; pWithIndex: Boolean);
    /// <summary>A list compiles only its own rules, no more than the rules alone.</summary>
    [Test] procedure List_CompilesOnlyItsRules;
    /// <summary>A list reports the stale and the unused markers that name one of its rules, and no others.</summary>
    [Test] procedure List_ReportsItsMarkers;
    /// <summary>review-marker-unused in a list still judges the markers of every rule.</summary>
    [Test] procedure List_MarkerRuleSeesEveryRule;
    /// <summary>`--output` without --json writes the text that went to stdout before, and says where.</summary>
    /// <param name="pVerb">The verb.</param>
    /// <param name="pTarget">What it checks: a file, or 'db' for the index.</param>
    [Test]
    [TestCase('file', 'lint,proj\UMark.pas')]
    [TestCase('folder', 'lint,proj')]
    [TestCase('settings file', 'lint,proj\app.ini')]
    [TestCase('project', 'lint-project,db')]
    [TestCase('check-ast', 'check-ast,proj\UMark.pas')]
    procedure Output_TakesTheText(const pVerb, pTarget: string);
    /// <summary>Copies of the index beside it (a backup, a scratch copy) change nothing in the answer of lint-all.</summary>
    [Test] procedure IndexCopy_ChangesNothing;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.StrUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  PROFILE_VARIABLE = 'DRAGLINT_PROFILE';
  RUN_MS   = 180000;
  MARKER_RULES = 'review-marker-';
  UNIT_ONE = 'unit UMark;'#10#10'interface'#10#10'type'#10'  TThing = class'#10'  private'#10'    FNever: Integer;'#10'  public'#10'    procedure Go(pCount: Integer);'#10'  end;'#10#10 +
    'procedure NobodyCalls;'#10#10'implementation'#10#10'uses'#10'  System.SysUtils;'#10#10'procedure NobodyCalls;'#10'begin'#10'  // Beep;'#10'  // Sleep(10);'#10'end;'#10#10 +
    'procedure TThing.Go(pCount: Integer);'#10'var'#10'  Unused: Integer;'#10'begin'#10'  try'#10'    Beep;'#10'  except'#10'  end;'#10'  try'#10'    BEEP; Sleep(4711);'#10 +
    '  except // dl:ok try-except-swallowed -- fixture'#10'  end;'#10'  if pcount = 4712 then Sleep(1); // dl:ok unused-local -- nothing here'#10'end;'#10#10'end.'#10;
  UNIT_TWO = 'unit UTwo;'#10#10'interface'#10#10'procedure Two;'#10#10'implementation'#10#10'procedure Two;'#10'var'#10'  Left: Integer;'#10'begin'#10'  try'#10'    Beep;'#10 +
    '  except'#10'  end;'#10'end;'#10#10'end.'#10;
  PROGRAM_TEXT = 'program App;'#10#10'uses'#10'  UMark in ''UMark.pas'','#10'  UTwo in ''UTwo.pas'';'#10#10'begin'#10'  Two;'#10'end.'#10;

procedure TDLV290TailsLintTest.SetupFixture;
begin
  TDLProcess.PlainDefaults:= True; { the MCP server is started without the switches the harness adds to lint }
  FFx:= TC4Fx.Create('v290tails');
  FFx.Put('proj\UMark.pas', UNIT_ONE);
  FFx.Put('proj\UTwo.pas', UNIT_TWO);
  FFx.Put('proj\App.dpr', PROGRAM_TEXT);
  FFx.Put('proj\app.ini', '[Db]'#10'Password=Winter2024xy'#10);
  FFx.Put('proj\drag-lint-lint.json', '{"disabled":["empty-procedure-body"]}');
  FDb:= FFx.P('app.sqlite');
  Assert.AreEqual(0, FFx.IndexProject(FFx.P('proj\App.dpr'), FDb).Code, 'the project is indexed');
end;

procedure TDLV290TailsLintTest.TearDownFixture;
begin
  FreeAndNil(FFx);
  TDLProcess.PlainDefaults:= False;
end;

function TDLV290TailsLintTest.Text(const pArgs: array of string): string;
begin
  Result:= TDLProcess.Run(TT3.Exe, pArgs, FFx.Work, RUN_MS).StdOut;
end;

{ The text of the tool's answer. Without a served index the session gets one of another project, as the server needs one. }
function TDLV290TailsLintTest.McpLint(const pPath: string; pServed: Boolean): string;
begin
  var Db: string:= FDb;
  if not pServed then
  begin
    Db:= FFx.P('other.sqlite');
    FFx.Put('other\UOther.pas', 'unit UOther;'#10'interface'#10'implementation'#10'end.'#10);
    if not TFile.Exists(Db) then FFx.Index(FFx.P('other'), Db);
  end;
  var Session: TT4fRpcResult:= TT4fRpc.McpSession(TT3.Exe, FFx.Work, Db,
    [TT4fRpc.Msg(1, 'initialize', '{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"t","version":"1"}}'),
     TT4fRpc.Msg(2, 'tools/call', '{"name":"lint","arguments":{"path":' + TT4fRpc.JStr(pPath) + '}}')], []);
  try
    Assert.IsNotNull(Session.Response(2), 'the tool answered');
    if not Session.Response(2).TryGetValue<string>('result.content[0].text', Result) then Result:= Session.Response(2).ToJSON;
  finally
    Session.Free;
  end;
end;

{ `<file>:<line>:<col>  [severity] rule: message` lines, in the order given. }
function FindingLines(const pText: string): string;
begin
  var Lines: TArray<string>:= nil;
  for var Line: TMatch in TRegEx.Matches(pText, '^.*:\d+:\d+  \[\w+\] [^\r\n]*', [roMultiLine]) do Lines:= Lines + [Line.Value];
  Result:= string.Join(#10, Lines);
end;

procedure TDLV290TailsLintTest.Mcp_IsTheCommandLine(const pPath: string; pServed: Boolean);
begin
  var Args: TArray<string>:= ['lint', FFx.P(pPath)];
  if pServed then Args:= Args + ['--db', FDb];
  var Want: string:= FindingLines(Text(Args));
  Assert.Contains(Want, 'try-except-swallowed', 'control: the command line reports');
  Assert.AreEqual(Want, FindingLines(McpLint(FFx.P(pPath), pServed)));
end;

procedure TDLV290TailsLintTest.Mcp_ReviewedIsSilent;
begin
  var Answer: string:= McpLint(FFx.P('proj\UMark.pas'), {pServed=}True);
  Assert.AreEqual(1, C4Cnt(Answer, 'try-except-swallowed:'), 'the one that is not reviewed: ' + Answer);
  FFx.Put('proj\UMark.pas', UNIT_ONE.Replace(' // dl:ok try-except-swallowed -- fixture', ''));
  try
    Assert.AreEqual(2, C4Cnt(McpLint(FFx.P('proj\UMark.pas'), {pServed=}True), 'try-except-swallowed:'), 'both without the comment');
  finally
    FFx.Put('proj\UMark.pas', UNIT_ONE);
  end;
end;

procedure TDLV290TailsLintTest.Mcp_SettingsCount;
begin
  Assert.Contains(McpLint(FFx.P('proj\UMark.pas'), {pServed=}True), 'unused-local:');
  FFx.Put('proj\drag-lint-lint.json', '{"disabled":["unused-local"]}');
  try
    Assert.DoesNotContain(McpLint(FFx.P('proj\UMark.pas'), {pServed=}True), 'unused-local:');
  finally
    FFx.Put('proj\drag-lint-lint.json', '{"disabled":["empty-procedure-body"]}');
  end;
end;

procedure TDLV290TailsLintTest.Mcp_NoSuchPath;
begin
  Assert.Contains(McpLint(FFx.P('proj\Nothing.pas'), {pServed=}True), 'lint path does not exist');
end;

{ rule|line|column of every finding, sorted. That includes the markers that name an asked rule. }
function TDLV290TailsLintTest.RowsOf(const pRuleArgument: string; pWithIndex: Boolean): TArray<string>;
begin
  Result:= nil;
  var Args: TArray<string>:= ['lint', FFx.P('proj\UMark.pas'), '--rule', pRuleArgument, '--json'];
  if pWithIndex then Args:= Args + ['--db', FDb];
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(Text(Args));
  try
    Assert.IsTrue(Doc is TJSONArray, pRuleArgument + ': an array');
    for var Row: TJSONValue in TJSONArray(Doc) do
      if Row.GetValue<string>('kind', '') <> 'notice' then
        Result:= Result + [Format('%s|%d|%d', [Row.GetValue<string>('rule'), Row.GetValue<Integer>('start_line'), Row.GetValue<Integer>('start_col')])];
  finally
    Doc.Free;
  end;
  TArray.Sort<string>(Result);
end;

procedure TDLV290TailsLintTest.List_IsTheSumOfItsRules(const pList: string; pWithIndex: Boolean);
begin
  var Want: TArray<string>:= nil;
  for var Id: string in pList.Split(['+']) do Want:= Want + RowsOf(Id, pWithIndex);
  TArray.Sort<string>(Want);
  Assert.IsTrue(Length(Want) > 0, 'control: the rules report');
  Assert.AreEqual(string.Join(#10, Want), string.Join(#10, RowsOf(pList.Replace('+', ','), pWithIndex)));
end;

function TDLV290TailsLintTest.CompiledRules(const pRuleArgument: string): Integer;
begin
  SetEnvironmentVariable(PROFILE_VARIABLE, '1');
  try
    Result:= 0;
    var Ran: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['lint', FFx.P('proj\UMark.pas'), '--rule', pRuleArgument], FFx.Work, RUN_MS);
    for var Load: TMatch in TRegEx.Matches(Ran.StdErr, '\[rule-load\] (\d+) rules compiled') do Inc(Result, Load.Groups[1].Value.ToInteger);
  finally
    SetEnvironmentVariable(PROFILE_VARIABLE, nil);
  end;
end;

procedure TDLV290TailsLintTest.List_CompilesOnlyItsRules;
begin
  var Alone: Integer:= CompiledRules('bare-except') + CompiledRules('empty-except');
  Assert.IsTrue(Alone > 0, 'control: the profile names the compiled rules');
  Assert.AreEqual(Alone, CompiledRules('bare-except,empty-except'));
end;

procedure TDLV290TailsLintTest.List_ReportsItsMarkers;
const
  DECLARED = '  Unused: Integer;';
begin
  FFx.Put('proj\UMark.pas', UNIT_ONE.Replace(DECLARED, DECLARED + ' // dl:ok unused-local@beef -- old'));
  try
    var Rows: string:= string.Join(#10, RowsOf('empty-except,unused-local', {pWithIndex=}False));
    Assert.AreEqual(1, C4Cnt(Rows, 'review-marker-stale\|'), 'the marker with an old hash: ' + Rows);
    Assert.AreEqual(1, C4Cnt(Rows, 'review-marker-unused\|'), 'the marker without a finding: ' + Rows);
    Rows:= string.Join(#10, RowsOf('bare-except,missing-begin-end', {pWithIndex=}False));
    Assert.DoesNotContain(Rows, MARKER_RULES, 'markers of rules that were not asked');
  finally
    FFx.Put('proj\UMark.pas', UNIT_ONE);
  end;
end;

procedure TDLV290TailsLintTest.List_MarkerRuleSeesEveryRule;
begin
  var Rows: string:= string.Join(#10, RowsOf('review-marker-unused,bare-except', {pWithIndex=}False));
  Assert.AreEqual(1, C4Cnt(Rows, 'review-marker-unused|'), 'only the marker without a finding: ' + Rows);
end;

{ lint-project writes NOTE: ... lines about the run before its answer; they stay on stdout. }
function WithoutNotes(const pText: string): string;
begin
  Result:= TRegEx.Replace(pText, '^NOTE: .*\r?\n', '', [roMultiLine]);
end;

procedure TDLV290TailsLintTest.Output_TakesTheText(const pVerb, pTarget: string);
begin
  var Args: TArray<string>:= [pVerb, '--db', FDb];
  if pTarget <> 'db' then Args:= [pVerb, FFx.P(pTarget)];
  if pVerb = 'check-ast' then Args:= Args + ['--db', FDb]; { it needs an index }
  var Want: string:= WithoutNotes(Text(Args));
  Assert.IsTrue(Trim(Want) <> '', 'control: a text');
  var Target: string:= FFx.P('answers\' + pVerb + '.txt');
  if TFile.Exists(Target) then TFile.Delete(Target);
  var Ran: TDLProcResult:= TDLProcess.Run(TT3.Exe, Args + ['--output', Target], FFx.Work, RUN_MS);
  Assert.IsTrue(TFile.Exists(Target), 'the file is written: ' + Ran.StdErr);
  Assert.AreEqual(Want, TFile.ReadAllText(Target, TEncoding.UTF8));
  Assert.AreEqual('', WithoutNotes(Ran.StdOut), 'stdout stays empty');
  Assert.Contains(Ran.StdErr, 'findings written to ' + Target);
end;

procedure TDLV290TailsLintTest.IndexCopy_ChangesNothing;
begin
  var Args: TArray<string>:= ['lint-all', '--db', FDb, '--json', '--enable', 'unused-public-symbol'];
  var Before: string:= Text(Args);
  Assert.Contains(Before, 'unused-public-symbol', 'control: a rule that asks other projects reports');
  for var Copy: string in TArray<string>.Create('app-copy.sqlite', 'app.bak.sqlite', 'scratch\app.sqlite') do
  begin
    TDirectory.CreateDirectory(ExtractFilePath(FFx.P(Copy)));
    TFile.Copy(FDb, FFx.P(Copy), {Overwrite=}True);
  end;
  Assert.AreEqual(Before, Text(Args));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290TailsLintTest);

end.