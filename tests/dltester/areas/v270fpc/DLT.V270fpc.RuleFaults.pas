unit DLT.V270fpc.RuleFaults;

/// <summary>2.7: a rule that raises costs only its own findings for that unit, in lint, lint-all, lint-project, the language
/// server and the MCP server. It is named on stderr and in the JSON answer, and the run is never a silent success. What says
/// that the run itself cannot go on (memory, a broken database, a cancel, unreadable settings) still ends it.</summary>
/// <remarks>Spawned engine runs; env DRAGLINT_TEST_FAULT names the rules that raise, `id/EClass` picks the exception class.
/// RED on the base: the switch plants nothing there, so no rule is missing and none is named.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Process,
  DLT.T2c4.Common;

type
  /// <summary>Checks with a planted raising rule, one path each.</summary>
  [TestFixture]
  [Category('v270fpc')]
  TDLV270RuleFaultsTest = class
  strict private
    FFx: TC4Fx;
    FDb: string;
    function Run(const pFault: string; const pArgs: array of string; pMayEnd: Boolean = False): TDLProcResult;
    procedure OnlyThatRuleIsMissing(const pRule, pSentence: string; const pArgs: array of string);
  public
    /// <summary>Creates the scratch project and its index.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>`lint FILE`: every other finding stays, the rule is named with file and message, one notice row.</summary>
    /// <param name="pRule">The rule that raises.</param>
    [Test]
    [TestCase('checker', 'unused-local')]
    [TestCase('later checker', 'raise-in-finally')]
    [TestCase('query', 'empty-except')]
    procedure LintLosesOnlyThatRule(const pRule: string);
    /// <summary>`lint-all`: the same for a per-file checker, a query rule and a project rule.</summary>
    /// <param name="pRule">The rule that raises.</param>
    /// <param name="pSentence">How the note about it starts; it names the group when rules run together.</param>
    [Test]
    [TestCase('checker', 'unused-local;rule unused-local: skipped for uFault.pas (', ';')]
    [TestCase('query', 'empty-except;rule empty-except: skipped for uFault.pas (', ';')]
    [TestCase('project rule', 'unused-public-symbol;rules god-class, unused-public-symbol, unused-private-member: skipped for uFault.pas (', ';')]
    [TestCase('project phase', 'internal-test-crash;rule internal-test-crash: skipped for the project (', ';')]
    procedure LintAllLosesOnlyThatRule(const pRule, pSentence: string);
    /// <summary>Two rules that raise in one unit are both named and the rest reports.</summary>
    [Test] procedure TwoFailingRulesAreBothNamed;
    /// <summary>`lint-project` goes on after a failing rule and does not exit 0.</summary>
    [Test] procedure LintProjectGoesOn;
    /// <summary>A unit without a finding: exit 0 without a fault, 2 with one.</summary>
    /// <param name="pRule">The rule that raises: a checker, or a rule that runs in a group.</param>
    [Test]
    [TestCase('checker', 'unused-local')]
    [TestCase('rule of a group', 'enum-raw-literal')]
    procedure CleanUnitExitsIncomplete(const pRule: string);
    /// <summary>The summary lines of lint-all and lint name the failed rules and their files, also with no finding (2.10).</summary>
    [Test] procedure SummaryCountsFailures;
    /// <summary>These still end the run: no findings array, an exit code above 1.</summary>
    /// <param name="pClass">The exception class.</param>
    /// <param name="pExit">The exit code it always had.</param>
    [Test]
    [TestCase('memory', 'EOutOfMemory,3')]
    [TestCase('broken database', 'EFDDBEngineException,3')]
    [TestCase('cancel', 'EAbort,3')]
    [TestCase('settings', 'ESettingsUnreadable,2')]
    procedure FatalStaysFatal(const pClass: string; pExit: Integer);
    /// <summary>The same for a rule that runs in a group: memory ends the run, it is not one more skipped rule.</summary>
    [Test] procedure FatalInAGroupStaysFatal;
    /// <summary>The language server publishes the other findings and one diagnostic that names the rule.</summary>
    [Test] procedure LspNamesTheRule;
    /// <summary>MCP `lint` and `run_ast_checks` answer, name the rule and are no error.</summary>
    [Test] procedure McpNamesTheRule;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.StrUtils,
  System.Generics.Collections,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Common;

const
  FAULT_ENV    = 'DRAGLINT_TEST_FAULT';
  NOTICE       = 'rule-skipped-error';
  FAULT_CLASS  = 'EInvalidOpException';
  RUN_MS       = 180000;
  FAULT_UNIT: array[0..29] of string = ('unit uFault;', '', 'interface', '', 'procedure Go;', 'procedure NobodyCalls;', '',
    'implementation', '', 'uses', '  System.SysUtils;', '', 'procedure NobodyCalls;', 'begin', 'end;', '', 'procedure Go;', 'var',
    '  Unused: Integer;', 'begin', '  try', '    Beep;', '  except', '  end;', '  try', '    Beep;', '  finally',
    '    raise Exception.Create(''x'');', '  end;', 'end;');
  CLEAN_UNIT: array[0..6] of string = ('unit uClean;', '', 'interface', '', 'implementation', '', 'end.');

{ rule|line of every finding, sorted; the notice rows apart, as text. }
function Shape(const pJson: string; out pNotices: TArray<string>): TArray<string>;
begin
  Result  := nil;
  pNotices:= nil;
  var Keep: TJSONValue:= nil;
  var Rows: TArray<TJSONValue>:= TT4s1.Rows(pJson, Keep);
  try
    for var Row: TJSONValue in Rows do
      if TT4s1.Str(Row, 'rule') = NOTICE then pNotices:= pNotices + [TT4s1.Str(Row, 'message')]
      else if TT4s1.Str(Row, 'kind') <> 'notice' then
        Result:= Result + [TT4s1.Str(Row, 'rule') + '|' + ExtractFileName(TT4s1.Str(Row, 'file_path')) + '|' + TT4s1.Str(Row, 'start_line')];
  finally
    Keep.Free;
  end;
  TArray.Sort<string>(Result);
end;

procedure TDLV270RuleFaultsTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v270faults');
  FFx.Put('proj\drag-lint-lint.json', '{ "enabled": ["empty-except", "empty-procedure-body"] }'); { OFF by default since 2.9 }
  FFx.Put('proj\uFault.pas', string.Join(#13#10, FAULT_UNIT) + #13#10#13#10'end.'#13#10);
  FFx.Put('proj\uClean.pas', string.Join(#13#10, CLEAN_UNIT) + #13#10);
  FFx.Put('proj\App.dpr', 'program App;'#13#10#13#10'uses'#13#10'  uFault in ''uFault.pas'';'#13#10#13#10'begin'#13#10'  Go;'#13#10'end.'#13#10);
  FFx.Put('proj\App.dproj', '<Project><PropertyGroup><MainSource>App.dpr</MainSource></PropertyGroup><ItemGroup>' +
    '<DelphiCompile Include="App.dpr"/><DCCReference Include="uFault.pas"/></ItemGroup></Project>');
  FDb:= FFx.P('fault.sqlite');
  Assert.AreEqual(0, Run('', ['index', FFx.P('proj'), '--db', FDb]).ExitCode, 'index exits 0');
end;

procedure TDLV270RuleFaultsTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

function TDLV270RuleFaultsTest.Run(const pFault: string; const pArgs: array of string; pMayEnd: Boolean): TDLProcResult;
begin
  SetEnvironmentVariable(FAULT_ENV, if pFault = '' then nil else PChar(pFault));
  try
    Result:= TDLProcess.Run(TT3.Exe, pArgs, FFx.Work, RUN_MS, pMayEnd);
  finally
    SetEnvironmentVariable(FAULT_ENV, nil);
  end;
end;

procedure TDLV270RuleFaultsTest.OnlyThatRuleIsMissing(const pRule, pSentence: string; const pArgs: array of string);
begin
  var Notes: TArray<string>;
  var Sound: TArray<string>:= Shape(Run('', pArgs).StdOut, Notes);
  Assert.AreEqual<Integer>(0, Length(Notes), 'no rule fails without the fault');
  var Want: TArray<string>:= nil;
  for var Row: string in Sound do
    if not StartsStr(pRule + '|', Row) then Want:= Want + [Row];
  if pRule <> 'internal-test-crash' then Assert.IsTrue(Length(Want) < Length(Sound), 'control: ' + pRule + ' reports in the sound run');
  Assert.IsTrue(Length(Want) > 0, 'control: other rules report too');
  var Res: TDLProcResult:= Run(pRule, pArgs);
  Assert.AreEqual(string.Join(#10, Want), string.Join(#10, Shape(Res.StdOut, Notes)), 'only the findings of the rule are missing');
  Assert.IsTrue(Res.StdErr.Contains(pSentence), 'stderr names the rule: ' + Res.StdErr);
  var Rows: Integer:= 0; { the fault is planted for every unit, so other units have rows too }
  for var Note: string in Notes do
    if Note.StartsWith(pSentence) then Inc(Rows);
  Assert.AreEqual(1, Rows, 'one row says the same: ' + string.Join(' / ', Notes));
  Assert.AreEqual(1, Res.ExitCode, 'findings: exit 1');
end;

procedure TDLV270RuleFaultsTest.LintLosesOnlyThatRule(const pRule: string);
begin
  OnlyThatRuleIsMissing(pRule, 'rule ' + pRule + ': skipped for uFault.pas (', ['lint', FFx.P('proj\uFault.pas'), '--db', FDb, '--library-db', 'none', '--json']);
end;

procedure TDLV270RuleFaultsTest.LintAllLosesOnlyThatRule(const pRule, pSentence: string);
begin
  OnlyThatRuleIsMissing(pRule, pSentence, ['lint-all', '--db', FDb, '--library-db', 'none', '--json']);
end;

procedure TDLV270RuleFaultsTest.TwoFailingRulesAreBothNamed;
begin
  var Res: TDLProcResult:= Run('unused-local,raise-in-finally', ['lint', FFx.P('proj\uFault.pas'), '--db', FDb, '--library-db', 'none', '--json']);
  var Notes: TArray<string>;
  var Left: string:= string.Join(#10, Shape(Res.StdOut, Notes));
  Assert.AreEqual<Integer>(2, Length(Notes), Res.StdErr);
  Assert.IsTrue(Left.Contains('empty-except|') and not Left.Contains('unused-local|') and not Left.Contains('raise-in-finally|'), Left);
end;

procedure TDLV270RuleFaultsTest.LintProjectGoesOn;
begin
  var Res: TDLProcResult:= Run('1', ['lint-project', '--db', FDb, '--json']);
  Assert.IsTrue(Res.StdErr.Contains('rule internal-test-crash: skipped for the project (EAccessViolation'), Res.StdErr);
  Assert.IsFalse(Res.StdErr.Contains('FATAL'), Res.StdErr);
  Assert.IsTrue((Res.ExitCode = 1) or (Res.ExitCode = 2), 'exit ' + Res.ExitCode.ToString);
end;

procedure TDLV270RuleFaultsTest.CleanUnitExitsIncomplete(const pRule: string);
begin
  var Args: TArray<string>:= ['lint', FFx.P('proj\uClean.pas'), '--rule', pRule, '--json'];
  Assert.AreEqual(0, Run('', Args).ExitCode, 'control: clean');
  var Res: TDLProcResult:= Run(pRule, Args);
  Assert.AreEqual(2, Res.ExitCode, 'incomplete: ' + Res.StdErr);
end;

procedure TDLV270RuleFaultsTest.SummaryCountsFailures;
begin
  var Res: TDLProcResult:= Run('unused-local/EConvertError', ['lint-all', '--db', FDb, '--library-db', 'none']);
  Assert.Contains(Res.StdOut, 'incomplete: 1 rule(s) failed on 3 file(s): unused-local (App.dpr, uClean.pas, uFault.pas)');
  { a group that runs together: every rule of it is lost and counted }
  Res:= Run('unused-public-symbol', ['lint-all', '--db', FDb, '--library-db', 'none']);
  Assert.Contains(Res.StdOut, 'incomplete: 3 rule(s) failed on ');
  Assert.Contains(Res.StdOut, 'unused-public-symbol (');
  Res:= Run('unused-local', ['lint', FFx.P('proj\uClean.pas'), '--rule', 'unused-local']);
  Assert.Contains(Res.StdOut, '0 finding(s) -- incomplete: 1 rule(s) failed on 1 file(s): unused-local (uClean.pas)');
end;

procedure TDLV270RuleFaultsTest.FatalStaysFatal(const pClass: string; pExit: Integer);
begin
  for var Verb: string in TArray<string>.Create('lint', 'lint-all') do
  begin
    var Args: TArray<string>:= [Verb, '--db', FDb, '--library-db', 'none', '--json'];
    if Verb = 'lint' then Args:= Args + [FFx.P('proj\uFault.pas')];
    var Res: TDLProcResult:= Run('unused-local/' + pClass, Args, {pMayEnd=}True);
    Assert.AreEqual(pExit, Res.ExitCode, Verb + ': ' + Res.StdErr);
    Assert.IsFalse(Res.StdOut.TrimLeft.StartsWith('['), Verb + ' gives no findings array');
  end;
end;

procedure TDLV270RuleFaultsTest.FatalInAGroupStaysFatal;
const
  FATAL_EXIT = 3;
begin
  var Res: TDLProcResult:= Run('enum-raw-literal/EOutOfMemory', ['lint', FFx.P('proj\uFault.pas'), '--enable', 'enum-raw-literal', '--db', FDb, '--library-db', 'none', '--json'], {pMayEnd=}True);
  Assert.AreEqual(FATAL_EXIT, Res.ExitCode, Res.StdErr);
end;

procedure TDLV270RuleFaultsTest.LspNamesTheRule;
begin
  var Pas: string:= FFx.P('proj\uFault.pas');
  var Open: string:= '{"textDocument":{"uri":' + TT4fRpc.JStr(TT4fRpc.FileUri(Pas)) + ',"languageId":"pascal","version":1,"text":' +
    TT4fRpc.JStr(TFile.ReadAllText(Pas, TEncoding.ASCII)) + '}}';
  SetEnvironmentVariable(FAULT_ENV, 'empty-except');
  var Session: TT4fRpcResult;
  try
    Session:= TT4fRpc.LspSession(TT3.Exe, FFx.Work, FDb, [TT4fLspReq.Note('textDocument/didOpen', Open)], []);
  finally
    SetEnvironmentVariable(FAULT_ENV, nil);
  end;
  try
    var Pubs: TArray<TJSONObject>:= Session.Notifications('textDocument/publishDiagnostics');
    Assert.IsTrue(Length(Pubs) > 0, 'a publish');
    var Named: Boolean:= False;
    var Others: Integer:= 0;
    for var D: TJSONValue in TT4s1.Arr(Pubs[High(Pubs)], 'params.diagnostics') do
      if TT4s1.Str(D, 'code') = NOTICE then Named:= Named or TT4s1.Str(D, 'message').Contains('rule empty-except: skipped for uFault.pas (' + FAULT_CLASS)
      else Inc(Others);
    Assert.IsTrue(Named, 'the rule is named');
    Assert.IsTrue(Others > 0, 'the other rules report');
  finally
    Session.Free;
  end;
end;

procedure TDLV270RuleFaultsTest.McpNamesTheRule;

  function Call(const pTool, pFault: string): string;
  begin
    SetEnvironmentVariable(FAULT_ENV, PChar(pFault));
    var Session: TT4fRpcResult;
    try
      Session:= TT4fRpc.McpSession(TT3.Exe, FFx.Work, FDb, ['{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"' + pTool +
        '","arguments":{"path":' + TT4fRpc.JStr(FFx.P('proj\uFault.pas')) + ',"target":' + TT4fRpc.JStr(FFx.P('proj\uFault.pas')) + '}}}'], []);
    finally
      SetEnvironmentVariable(FAULT_ENV, nil);
    end;
    try
      Result:= Session.Proc.StdOut;
    finally
      Session.Free;
    end;
  end;

begin
  var Lint: string:= Call('lint', 'empty-except');
  Assert.IsTrue(Lint.Contains('rule empty-except: skipped for uFault.pas (' + FAULT_CLASS), Lint);
  Assert.IsTrue(Lint.Contains('empty-procedure-body'), 'another rule reports: ' + Lint);
  Assert.IsFalse(Lint.Contains('"isError":true'), Lint);
  var Ast: string:= Call('run_ast_checks', 'syntax-error');
  Assert.IsTrue(Ast.Contains('skipped') and Ast.Contains('rule syntax-error: skipped for uFault.pas (' + FAULT_CLASS), Ast);
  Assert.IsFalse(Ast.Contains('"isError":true'), Ast);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV270RuleFaultsTest);

end.
