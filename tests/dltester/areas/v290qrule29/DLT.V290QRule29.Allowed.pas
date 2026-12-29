unit DLT.V290QRule29.Allowed;

/// <summary>The rules that came with a project run only after the user has allowed them as they are, and then also in `lint-project` and the MCP server.</summary>
/// <remarks>Category v290qrule29. LOCALAPPDATA of the engine is a folder of the fixture, so the answers of this machine are neither read nor changed.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.T4f.Common;

type
  /// <summary>Gives the engine a place of its own for the user's answers, for the life of this object.</summary>
  TDLOwnUserFolder = class
  strict private
    FBefore: string;
  public
    /// <summary>Sets LOCALAPPDATA of this process and of what it starts.</summary>
    /// <param name="pFolder">The folder; it need not exist.</param>
    constructor Create(const pFolder: string);
    destructor Destroy; override;
  end;

  /// <summary>A project with one rule of its own that reports every class whose name starts with TBad.</summary>
  [TestFixture]
  [Category('v290qrule29')]
  TDLV290RuleAllowTest = class
  private
    FFx: TC4Fx;
    FUser: TDLOwnUserFolder;
    FDb: string;
    FRules: string;
    function Lint(const pVerb: string; const pMore: array of string): TC4Res;
    function McpLint(const pPath: string): string;
    procedure Allow;
  public
    [Setup] procedure Setup;
    [TearDown] procedure TearDown;
    /// <summary>Nothing of the project runs before the user said yes; the run says so and does not end with 0.</summary>
    [Test]
    [TestCase('lint-all', 'lint-all')]
    [TestCase('lint-project', 'lint-project')]
    procedure NotAllowed_DoesNotRun(const pVerb: string);
    /// <summary>One yes is enough for every later run of the same rules; --revoke takes it back.</summary>
    [Test] procedure Allow_OnceAndRevoke;
    /// <summary>A rule file that is added after the yes does not run before a second yes; the others go on.</summary>
    [Test] procedure Allow_LaterFileIsAskedFor;
    /// <summary>A rule file, or the file with its query, that changes after the yes does not run before a second yes.</summary>
    [Test] procedure Allow_ChangedFileIsAskedFor;
    /// <summary>The path of one rule file allows that rule only.</summary>
    [Test] procedure Allow_OneFile;
    /// <summary>A yes stored by drag-lint 2.11 named no files, so it allows none.</summary>
    [Test] procedure Allow_OfOldVersionIsAskedAgain;
    /// <summary>--dry-run asks and stores nothing; a wrong folder is refused.</summary>
    [Test] procedure Allow_DryRunAndRefusals;
    /// <summary>A copy of the project in another folder is not allowed.</summary>
    [Test] procedure Allow_IsForOneFolder;
    /// <summary>A rule that is not allowed does not replace the user's own rule with the same id.</summary>
    [Test] procedure NotAllowed_ReplacesNothing;
    /// <summary>A project whose rules are all off says nothing.</summary>
    [Test] procedure NotAllowed_RulesOffAreSilent;
    /// <summary>`lint-project` reports the rows, and --rule, --disable and dl:ok work there.</summary>
    [Test] procedure LintProject_Rows;
    /// <summary>`lint-project` stops a slow rule, names a refused one, and the index keeps its bytes.</summary>
    [Test] procedure LintProject_Limits;
    /// <summary>The MCP tool lint: refused before the yes, the rows of the file or the folder after it, a slow rule is named.</summary>
    [Test] procedure Mcp_Lint;
    /// <summary>The language server publishes no row before the yes.</summary>
    [Test] procedure Lsp_NotAllowed;
    /// <summary>"Alert on a new match": the recipe of the wiki page ends with 1 only for the new row.</summary>
    [Test] procedure Recipe_OnlyTheNewRow;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  System.JSON,
  DLT.T3s1.Common;

const
  USER_VARIABLE = 'LOCALAPPDATA';
  RULE_FILE = 'src\_D-RAG\rules\own-bad-type.dlrule.json';
  RULE = '{"id":"own-bad-type","title":"A type is called bad","severity":"warning","message":"{symbol} is bad","sql":' +
    '"SELECT f.path AS file, s.start_line AS line, s.start_col AS col, s.name AS symbol FROM symbols s JOIN files f ON f.id = s.file_id WHERE s.kind = ''class'' AND s.name LIKE ''TBad%''"}';
  SLOW_RULE = '{"id":"own-slow","title":"slow","severity":"warning","timeout_ms":300,"sql":' +
    '"SELECT path AS file, 1 AS line, trim(printf(''%.*c'', 400000, ''a''), printf(''%.*c'', 400000, ''b'') || ''a'') AS message FROM files"}';
  CLASS_UNIT = 'unit %s;'#10'interface'#10'type'#10'  %s = class'#10'  end;'#10'implementation'#10'end.'#10;
  NOT_ALLOWED = 'is not allowed on this machine';
  NEW_OR_CHANGED = 'because they are new or changed';

constructor TDLOwnUserFolder.Create(const pFolder: string);
begin
  inherited Create;
  FBefore:= GetEnvironmentVariable(USER_VARIABLE);
  SetEnvironmentVariable(USER_VARIABLE, PChar(pFolder));
end;

destructor TDLOwnUserFolder.Destroy;
begin
  SetEnvironmentVariable(USER_VARIABLE, PChar(FBefore));
  inherited;
end;

procedure TDLV290RuleAllowTest.Setup;
begin
  FFx:= TC4Fx.Create('qrule29a');
  FUser:= TDLOwnUserFolder.Create(FFx.P('user'));
  FFx.Put('src\UA.pas', Format(CLASS_UNIT, ['UA', 'TBadOne']));
  FFx.Put('src\sub\UB.pas', Format(CLASS_UNIT, ['UB', 'TBadTwo']));
  FFx.Put(RULE_FILE, RULE);
  FRules:= FFx.P('src\_D-RAG\rules');
  FDb:= FFx.P('src\_D-RAG\p.sqlite');
  var Ran: TC4Res:= FFx.Index(FFx.P('src'), FDb);
  Assert.AreEqual(0, Ran.Code, Ran.Out);
end;

procedure TDLV290RuleAllowTest.TearDown;
begin
  FreeAndNil(FUser);
  FreeAndNil(FFx);
end;

function TDLV290RuleAllowTest.Lint(const pVerb: string; const pMore: array of string): TC4Res;
begin
  var Args: TArray<string>:= [pVerb, '--db', FDb, '--library-db', 'none'];
  for var More: string in pMore do Args:= Args + [More];
  Result:= FFx.Run(Args);
end;

procedure TDLV290RuleAllowTest.Allow;
begin
  var Ran: TC4Res:= FFx.Run(['rule-allow', FRules]);
  Assert.AreEqual(0, Ran.Code, Ran.Out);
end;

{ The text the tool lint answers. }
function TDLV290RuleAllowTest.McpLint(const pPath: string): string;
begin
  var Session: TT4fRpcResult:= TT4fRpc.McpSession(TT3.Exe, FFx.Work, FDb,
    [TT4fRpc.Msg(1, 'initialize', '{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"t","version":"1"}}'),
     TT4fRpc.Msg(2, 'tools/call', '{"name":"lint","arguments":{"path":' + TT4fRpc.JStr(pPath) + '}}')], []);
  try
    Assert.IsNotNull(Session.Response(2), 'the tool answered');
    Result:= Session.Response(2).ToJSON;
  finally
    Session.Free;
  end;
end;

procedure TDLV290RuleAllowTest.NotAllowed_DoesNotRun(const pVerb: string);
begin
  var Ran: TC4Res:= Lint(pVerb, ['--rule', 'own-bad-type']);
  Assert.AreEqual(2, Ran.Code, Ran.Out);
  Assert.DoesNotContain(Ran.Out, 'TBadOne is bad');
  Assert.AreEqual(1, C4Cnt(Ran.Out, NOT_ALLOWED), Ran.Out);
  Assert.Contains(Ran.Out, 'rule-allow "' + FRules + '"');
  FFx.OutOnly:= True;
  Assert.Contains(Lint(pVerb, ['--json']).Out, '"index-rules-not-allowed"');
end;

procedure TDLV290RuleAllowTest.Allow_OnceAndRevoke;
begin
  Allow;
  Assert.Contains(Lint('lint-all', ['--rule', 'own-bad-type']).Out, 'TBadOne is bad');
  var Ran: TC4Res:= Lint('lint-all', ['--rule', 'own-bad-type']);
  Assert.AreEqual(1, Ran.Code, Ran.Out);
  Assert.DoesNotContain(Ran.Out, 'did not run');
  Assert.AreEqual(0, FFx.Run(['rule-allow', '--db', FDb, '--revoke']).Code);
  Assert.Contains(Lint('lint-all', ['--rule', 'own-bad-type']).Out, NOT_ALLOWED);
end;

procedure TDLV290RuleAllowTest.Allow_LaterFileIsAskedFor;
begin
  Allow;
  FFx.Put('src\_D-RAG\rules\own-later.dlrule.json', RULE.Replace('own-bad-type', 'own-later').Replace('is bad"', 'came later"'));
  var Ran: TC4Res:= Lint('lint-all', ['--rule', 'own-later,own-bad-type']);
  Assert.DoesNotContain(Ran.Out, 'TBadOne came later', 'nobody has read the new file');
  Assert.Contains(Ran.Out, NEW_OR_CHANGED + ' since you allowed the others: own-later.');
  Assert.Contains(Ran.Out, 'TBadOne is bad', 'the rule that was allowed goes on');
  Ran:= FFx.Run(['rule-allow', '--db', FDb, '--dry-run']);
  Assert.AreEqual(1, Ran.Code, Ran.Out);
  Assert.Contains(Ran.Out, '(own-later.dlrule.json)  -- not allowed');
  Assert.Contains(Ran.Out, '1 not allowed');
  Allow;
  Ran:= Lint('lint-all', ['--rule', 'own-later']);
  Assert.AreEqual(1, Ran.Code, Ran.Out);
  Assert.Contains(Ran.Out, 'TBadOne came later');
end;

procedure TDLV290RuleAllowTest.Allow_ChangedFileIsAskedFor;
const
  FROM_FILE = '{"id":"own-from-file","title":"from a file","severity":"warning","sql_file":"q.sql"}';
begin
  FFx.Put('src\_D-RAG\rules\own-from-file.dlrule.json', FROM_FILE);
  FFx.Put('src\_D-RAG\rules\q.sql', 'SELECT path AS file, 1 AS line FROM files');
  Allow;
  Assert.Contains(Lint('lint-all', ['--rule', 'own-from-file']).Out, 'own-from-file: from a file', 'positive control');
  FFx.Put('src\_D-RAG\rules\q.sql', 'SELECT path AS file, 2 AS line FROM files');
  var Ran: TC4Res:= Lint('lint-all', ['--rule', 'own-from-file']);
  Assert.AreEqual(2, Ran.Code, Ran.Out);
  Assert.Contains(Ran.Out, NEW_OR_CHANGED);
  FFx.Put(RULE_FILE, RULE.Replace('is bad"', 'is changed"'));
  Ran:= Lint('lint-all', ['--rule', 'own-bad-type']);
  Assert.AreEqual(2, Ran.Code, Ran.Out);
  Assert.DoesNotContain(Ran.Out, 'TBadOne is changed');
  Allow;
  Assert.Contains(Lint('lint-all', ['--rule', 'own-bad-type']).Out, 'TBadOne is changed');
end;

procedure TDLV290RuleAllowTest.Allow_OneFile;
begin
  FFx.Put('src\_D-RAG\rules\own-mine.dlrule.json', RULE.Replace('own-bad-type', 'own-mine').Replace('is bad"', 'is mine"'));
  Assert.AreEqual(0, FFx.Run(['rule-allow', FRules + '\own-mine.dlrule.json']).Code);
  var Ran: TC4Res:= Lint('lint-all', ['--rule', 'own-mine,own-bad-type']);
  Assert.Contains(Ran.Out, 'TBadOne is mine');
  Assert.DoesNotContain(Ran.Out, 'TBadOne is bad');
  Assert.AreEqual(0, FFx.Run(['rule-allow', FRules + '\own-mine.dlrule.json', '--dry-run']).Code);
  Assert.AreEqual(1, FFx.Run(['rule-allow', FRules, '--dry-run']).Code, 'the other rule still waits');
  Assert.AreEqual(2, FFx.Run(['rule-allow', FRules + '\own-none.dlrule.json']).Code, 'no such file');
  Assert.AreEqual(2, FFx.Run(['rule-allow', FRules + '\own-mine.dlrule.json', '--revoke']).Code, 'back only for the folder');
end;

procedure TDLV290RuleAllowTest.Allow_OfOldVersionIsAskedAgain;
begin
  Allow;
  var Answers: TArray<string>:= TDirectory.GetFiles(FFx.P('user\drag-lint\own-rules-allowed'));
  Assert.AreEqual<Integer>(1, Length(Answers));
  TFile.WriteAllText(Answers[0], LowerCase(FRules), TEncoding.UTF8);
  Assert.Contains(Lint('lint-all', ['--rule', 'own-bad-type']).Out, NOT_ALLOWED);
end;

procedure TDLV290RuleAllowTest.Allow_DryRunAndRefusals;
begin
  var Ran: TC4Res:= FFx.Run(['rule-allow', '--db', FDb, '--dry-run']);
  Assert.AreEqual(1, Ran.Code, Ran.Out);
  Assert.Contains(Ran.Out, 'own-bad-type  on  A type is called bad');
  Assert.IsFalse(TDirectory.Exists(FFx.P('user\drag-lint\own-rules-allowed')), 'a question stores nothing');
  Assert.AreEqual(2, FFx.Run(['rule-allow']).Code, 'no folder');
  Assert.AreEqual(2, FFx.Run(['rule-allow', FFx.P('src')]).Code, 'not a folder of rules');
  Assert.AreEqual(2, FFx.Run(['rule-allow', FFx.P('src\none\_D-RAG\rules')]).Code, 'no such folder');
  Allow;
  Assert.AreEqual(0, FFx.Run(['rule-allow', '--db', FDb, '--dry-run']).Code);
  FFx.OutOnly:= True;
  Ran:= FFx.Run(['rule-allow', FRules + '\', '--dry-run', '--json']);
  Assert.IsTrue(C4IsTrue(Ran.J, 'allowed'), Ran.Out);
  Assert.AreEqual(1, C4Len(Ran.J, 'rules'), Ran.Out);
end;

procedure TDLV290RuleAllowTest.Allow_IsForOneFolder;
begin
  Allow;
  TDirectory.Copy(FFx.P('src'), FFx.P('copy'));
  FDb:= FFx.P('copy\_D-RAG\p.sqlite');
  Assert.Contains(Lint('lint-all', ['--rule', 'own-bad-type']).Out, NOT_ALLOWED);
end;

procedure TDLV290RuleAllowTest.NotAllowed_ReplacesNothing;
begin
  FFx.Put('mine\own-bad-type.dlrule.json', RULE.Replace('is bad"', 'comes from mine"'));
  var Ran: TC4Res:= Lint('lint-all', ['--rule', 'own-bad-type', '--rules-dir', FFx.P('mine')]);
  Assert.Contains(Ran.Out, 'TBadOne comes from mine');
  Assert.Contains(Ran.Out, NOT_ALLOWED);
end;

procedure TDLV290RuleAllowTest.NotAllowed_RulesOffAreSilent;
begin
  FFx.Put(RULE_FILE, RULE.Replace('"sql"', '"enabled":false,"sql"'));
  Assert.DoesNotContain(Lint('lint-all', []).Out, NOT_ALLOWED);
  Assert.DoesNotContain(Lint('lint-project', []).Out, NOT_ALLOWED);
end;

procedure TDLV290RuleAllowTest.LintProject_Rows;
begin
  Allow;
  var Ran: TC4Res:= Lint('lint-project', ['--rule', 'own-bad-type']);
  Assert.AreEqual(1, Ran.Code, Ran.Out);
  Assert.Contains(Ran.Out, 'UA.pas:4:3  [warning] own-bad-type: TBadOne is bad');
  Assert.Contains(Ran.Out, 'TBadTwo is bad');
  Assert.Contains(Lint('lint-project', []).Out, 'TBadOne is bad', 'without --rule');
  Assert.DoesNotContain(Lint('lint-project', ['--disable', 'own-bad-type']).Out, 'is bad');
  Assert.DoesNotContain(Lint('lint-project', ['--rule', 'god-class']).Out, 'is bad');
  Assert.AreEqual(0, FFx.Run(['allow', FFx.P('src\UA.pas'), '--fix-line', '4', '--fix-rule', 'own-bad-type', '--reason', 'kept for the old clients', '--apply', '--db', FDb]).Code);
  Assert.AreEqual(0, FFx.Index(FFx.P('src'), FDb).Code);
  Ran:= Lint('lint-project', ['--rule', 'own-bad-type']);
  Assert.DoesNotContain(Ran.Out, 'TBadOne is bad');
  Assert.Contains(Ran.Out, 'TBadTwo is bad');
end;

procedure TDLV290RuleAllowTest.LintProject_Limits;
begin
  var Before: string:= THashSHA2.GetHashStringFromFile(FDb);
  FFx.Put('src\_D-RAG\rules\own-slow.dlrule.json', SLOW_RULE);
  FFx.Put('src\_D-RAG\rules\own-write.dlrule.json', '{"id":"own-write","title":"w","severity":"warning","sql":"WITH x AS (SELECT 1) DELETE FROM files"}');
  Allow;
  Assert.AreEqual(2, Lint('lint-project', ['--rule', 'own-slow']).Code);
  var Ran: TC4Res:= Lint('lint-project', []);
  Assert.Contains(Ran.Out, 'stopped after 300 ms');
  Assert.Contains(Ran.Out, 'refused: DELETE');
  Assert.Contains(Ran.Out, 'TBadOne is bad', 'the good rule reports');
  Assert.AreEqual(Before, THashSHA2.GetHashStringFromFile(FDb), 'the index keeps its bytes');
end;

procedure TDLV290RuleAllowTest.Mcp_Lint;
begin
  var Answer: string:= McpLint(FFx.P('src\UA.pas'));
  Assert.DoesNotContain(Answer, 'TBadOne is bad');
  Assert.Contains(Answer, NOT_ALLOWED);
  Allow;
  Answer:= McpLint(FFx.P('src\UA.pas'));
  Assert.Contains(Answer, 'TBadOne is bad');
  Assert.DoesNotContain(Answer, 'TBadTwo is bad');
  Assert.DoesNotContain(Answer, NOT_ALLOWED);
  Answer:= McpLint(FFx.P('src\sub'));
  Assert.Contains(Answer, 'TBadTwo is bad');
  Assert.DoesNotContain(Answer, 'TBadOne is bad');
  FFx.Put('src\_D-RAG\rules\own-slow.dlrule.json', SLOW_RULE);
  Allow;
  Answer:= McpLint(FFx.P('src\UA.pas'));
  Assert.Contains(Answer, 'stopped after 300 ms');
  Assert.Contains(Answer, 'TBadOne is bad');
  FFx.Put('src\drag-lint-lint.json', '{"disabled":["own-bad-type","own-slow"]}');
  Assert.DoesNotContain(McpLint(FFx.P('src\UA.pas')), 'is bad', 'the configuration counts');
end;

procedure TDLV290RuleAllowTest.Lsp_NotAllowed;

  function Published: string;
  begin
    var Open: string:= '{"textDocument":{"uri":' + TT4fRpc.JStr(TT4fRpc.FileUri(FFx.P('src\UA.pas'))) + ',"languageId":"pascal","version":1,"text":' +
      TT4fRpc.JStr(FFx.Text('src\UA.pas')) + '}}';
    var Session: TT4fRpcResult:= TT4fRpc.LspSession(TT3.Exe, FFx.Work, FDb, [TT4fLspReq.Note('textDocument/didOpen', Open)], []);
    try
      Result:= '';
      for var Message: TJSONObject in Session.Notifications('textDocument/publishDiagnostics') do Result:= Result + Message.ToJSON;  // dl:ok concat-in-loop@53df -- REVIEWED 2026-12-25 QRULE29-B: a handful of messages of one test session
    finally
      Session.Free;
    end;
  end;

begin
  Assert.DoesNotContain(Published, 'TBadOne is bad');
  Allow;
  Assert.Contains(Published, 'TBadOne is bad');
end;

procedure TDLV290RuleAllowTest.Recipe_OnlyTheNewRow;
begin
  Allow;
  var Base: string:= FFx.P('own-bad-type.baseline.json');
  Lint('lint-all', ['--rule', 'own-bad-type', '--write-baseline', Base]);
  Assert.AreEqual(0, Lint('lint-all', ['--rule', 'own-bad-type', '--baseline', Base]).Code, 'nothing new');
  FFx.Put('src\UC.pas', Format(CLASS_UNIT, ['UC', 'TBadNew']));
  Assert.AreEqual(0, FFx.Index(FFx.P('src'), FDb).Code);
  var Ran: TC4Res:= Lint('lint-all', ['--rule', 'own-bad-type', '--baseline', Base]);
  Assert.AreEqual(1, Ran.Code, Ran.Out);
  Assert.Contains(Ran.Out, 'TBadNew is bad');
  Assert.DoesNotContain(Ran.Out, 'TBadOne is bad');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290RuleAllowTest);

end.