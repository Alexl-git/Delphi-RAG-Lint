unit DLT.V290QRule29.Lint;

/// <summary>A rule on the index reports its rows as ordinary findings of `lint`, `lint-all` and the language server.</summary>
/// <remarks>Category v290qrule29. The rule of the fixture reports every type whose name starts with TBad.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.V290QRule29.Allowed;

type
  /// <summary>The rule in a run, its markers, its switches, its failures, and the shipped samples.</summary>
  [TestFixture]
  [Category('v290qrule29')]
  TDLV290IndexRuleLintTest = class
  private
    FFx: TC4Fx;
    FUser: TDLOwnUserFolder;
    FDb: string;
    function LintAll(const pMore: array of string): TC4Res;
    function LintUnit(const pUnit: string; const pMore: array of string): TC4Res;
    procedure PutRule(const pName, pJson: string);
    function Hits(const pRan: TC4Res; const pRule: string = 'own-bad-type'): Integer;
  public
    [Setup] procedure Setup;
    [TearDown] procedure TearDown;
    /// <summary>The rows are findings at their place; with the rule off, or without the file, there are none.</summary>
    [Test] procedure Rows_AreFindings;
    /// <summary>A rule from --rules-dir runs too; one of the project with the same id replaces it.</summary>
    [Test] procedure RulesDir_AndProjectWins;
    /// <summary>`lint` of one file gives only the rows of that file.</summary>
    [Test] procedure Lint_OneFile;
    /// <summary>--rule, --disable, --enable and the severity in the configuration work as for any rule.</summary>
    [Test] procedure Switches;
    /// <summary>dl:ok silences the row; when the row is gone, or the rule failed, the marker is unused or left alone.</summary>
    [Test] procedure Marker_SilencesAndGoesUnused;
    /// <summary>A baseline hides the old row and shows the new one.</summary>
    [Test] procedure Baseline_OnlyNewRows;
    /// <summary>rules --json, explain and SARIF know the rule.</summary>
    [Test] procedure Catalog_ExplainSarif;
    /// <summary>A broken, a refused and a slow rule each give one notice and exit code 2; the good rule still reports.</summary>
    [Test] procedure Failure_NeverStopsTheRun;
    /// <summary>A rule the index is too small for, and a row limit, are said and leave the exit code alone.</summary>
    [Test] procedure Limits_AreSaid;
    /// <summary>The language server publishes the row.</summary>
    [Test] procedure Lsp_PublishesTheRow;
    /// <summary>Each shipped sample is off, and finds its case and nothing else when it is asked for.</summary>
    [Test]
    [TestCase('query', 'own-query-outside-datamodule,UMain.pas:5')]
    [TestCase('layer', 'own-form-uses-data-layer,UMain.pas:3')]
    [TestCase('caller', 'own-routine-without-caller,USvc.pas:4')]
    [TestCase('table', 'own-sql-names-table,USql.pas:5')]
    [TestCase('members', 'own-class-member-count,UBig.pas:4')]
    procedure Sample_FindsItsCase(const pRule, pPlace: string);
  end;

implementation

// positive-control: own-query-outside-datamodule
// positive-control: own-form-uses-data-layer
// positive-control: own-routine-without-caller
// positive-control: own-sql-names-table
// positive-control: own-class-member-count

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Common;

const
  RULE_FILE = 'src\_D-RAG\rules\own-bad-type.dlrule.json';
  RULE = '{"id":"own-bad-type","title":"A type is called bad","severity":"warning","message":"{symbol} is bad","enabled":%s,' +
    '"sql":["SELECT f.path AS file, s.start_line AS line, s.start_col AS col, s.name AS symbol",' +
    '"FROM symbols s JOIN files f ON f.id = s.file_id WHERE s.kind = ''class'' AND s.name LIKE ''TBad%%''"]}';
  UNIT_A = 'unit UA;'#10'interface'#10'type'#10'  TBadOne = class'#10'  end;'#10'implementation'#10'end.'#10;
  UNIT_B = 'unit UB;'#10'interface'#10'type'#10'  TBadTwo = class'#10'  end;'#10'  TGood = class'#10'  end;'#10'implementation'#10'end.'#10;

procedure TDLV290IndexRuleLintTest.Setup;
begin
  FFx:= TC4Fx.Create('qrule29l');
  FUser:= TDLOwnUserFolder.Create(FFx.P('user'));
  FFx.Put('src\UA.pas', UNIT_A);
  FFx.Put('src\UB.pas', UNIT_B);
  FDb:= FFx.P('src\_D-RAG\p.sqlite');
  TDirectory.CreateDirectory(FFx.P('src\_D-RAG'));
  PutRule(RULE_FILE, Format(RULE, ['true']));
  var Ran: TC4Res:= FFx.Index(FFx.P('src'), FDb);
  Assert.AreEqual(0, Ran.Code, Ran.Out);
end;

procedure TDLV290IndexRuleLintTest.TearDown;
begin
  FreeAndNil(FUser);
  FreeAndNil(FFx);
end;

procedure TDLV290IndexRuleLintTest.PutRule(const pName, pJson: string);
begin
  FFx.Put(pName, pJson);
  if pName.StartsWith('src\') then
    Assert.AreEqual(0, FFx.Run(['rule-allow', FFx.P('src\_D-RAG\rules')]).Code, 'the user allows the rules of the project as they are now');
end;

function TDLV290IndexRuleLintTest.LintAll(const pMore: array of string): TC4Res;
begin
  var Args: TArray<string>:= ['lint-all', '--db', FDb, '--library-db', 'none'];
  for var More: string in pMore do Args:= Args + [More];
  Result:= FFx.Run(Args);
end;

function TDLV290IndexRuleLintTest.LintUnit(const pUnit: string; const pMore: array of string): TC4Res;
begin
  var Args: TArray<string>:= ['lint', FFx.P(pUnit), '--db', FDb];
  for var More: string in pMore do Args:= Args + [More];
  Result:= FFx.Run(Args);
end;

{ The findings of a rule in a text report. }
function TDLV290IndexRuleLintTest.Hits(const pRan: TC4Res; const pRule: string): Integer;
begin
  Result:= C4Cnt(pRan.Out, '(?m)^\s*\S.*\]\s+' + pRule + ': ');
end;

procedure TDLV290IndexRuleLintTest.Rows_AreFindings;
begin
  var Ran: TC4Res:= LintAll(['--rule', 'own-bad-type']);
  Assert.AreEqual(1, Ran.Code, Ran.Out);
  Assert.Contains(Ran.Out, 'UA.pas:4:3');
  Assert.Contains(Ran.Out, 'TBadOne is bad');
  Assert.Contains(Ran.Out, 'TBadTwo is bad');
  Assert.DoesNotContain(Ran.Out, 'TGood');
  Assert.AreEqual(2, Hits(LintAll([])), 'without --rule');
  PutRule(RULE_FILE, Format(RULE, ['false']));
  Assert.AreEqual(0, Hits(LintAll([])), 'the rule is off');
  Assert.AreEqual(2, Hits(LintAll(['--rule', 'own-bad-type'])), 'off, but asked for');
  TFile.Delete(FFx.P(RULE_FILE));
  Assert.AreEqual(2, LintAll(['--rule', 'own-bad-type']).Code, 'no file: the id is unknown');
end;

procedure TDLV290IndexRuleLintTest.RulesDir_AndProjectWins;
begin
  PutRule('mine\own-bad-type.dlrule.json', Format(RULE, ['true']).Replace('is bad"', 'comes from mine"'));
  Assert.DoesNotContain(LintAll(['--rule', 'own-bad-type', '--rules-dir', FFx.P('mine')]).Out, 'comes from mine');
  TFile.Delete(FFx.P(RULE_FILE));
  var Ran: TC4Res:= LintAll(['--rule', 'own-bad-type', '--rules-dir', FFx.P('mine')]);
  Assert.AreEqual(1, Ran.Code, Ran.Out);
  Assert.Contains(Ran.Out, 'TBadOne comes from mine');
end;

procedure TDLV290IndexRuleLintTest.Lint_OneFile;
begin
  var Ran: TC4Res:= LintUnit('src\UA.pas', []);
  Assert.AreEqual(1, Hits(Ran), Ran.Out);
  Assert.Contains(Ran.Out, 'TBadOne is bad');
  Assert.DoesNotContain(Ran.Out, 'TBadTwo is bad');
end;

procedure TDLV290IndexRuleLintTest.Switches;
begin
  Assert.AreEqual(0, Hits(LintAll(['--disable', 'own-bad-type'])), '--disable');
  Assert.AreEqual(0, Hits(LintAll(['--rule', 'unused-global'])), 'another rule');
  PutRule(RULE_FILE, Format(RULE, ['false']));
  Assert.AreEqual(2, Hits(LintAll(['--enable', 'own-bad-type'])), '--enable');
  Assert.AreEqual(1, Hits(LintUnit('src\UB.pas', ['--enable', 'own-bad-type'])), 'lint --enable');
  FFx.Put('src\drag-lint-lint.json', '{"enabled":["own-bad-type"],"severity":{"own-bad-type":"error"}}');
  Assert.IsTrue(C4Rx(LintAll(['--config', FFx.P('src\drag-lint-lint.json')]).Out, '\[error\]\s+own-bad-type: '), 'the severity of the configuration');
end;

procedure TDLV290IndexRuleLintTest.Marker_SilencesAndGoesUnused;
begin
  var Ran: TC4Res:= FFx.Run(['allow', FFx.P('src\UA.pas'), '--fix-line', '4', '--fix-rule', 'own-bad-type', '--reason', 'kept for the old clients', '--apply', '--db', FDb]);
  Assert.AreEqual(0, Ran.Code, Ran.Out);
  Assert.Contains(FFx.Text('src\UA.pas'), 'dl:ok own-bad-type');
  Assert.AreEqual(0, FFx.Index(FFx.P('src'), FDb).Code);
  Ran:= LintAll([]);
  Assert.AreEqual(1, Hits(Ran), Ran.Out);
  Assert.DoesNotContain(Ran.Out, 'TBadOne is bad');
  Assert.AreEqual(0, Hits(Ran, 'review-marker-unused'), 'the marker is in use');

  PutRule(RULE_FILE, Format(RULE, ['true']).Replace('TBad%', 'TBadT%'));
  Assert.AreEqual(1, Hits(LintAll([]), 'review-marker-unused'), 'the row is gone');
  Assert.AreEqual(1, Hits(LintUnit('src\UA.pas', []), 'review-marker-unused'), 'the same in lint');
  PutRule(RULE_FILE, Format(RULE, ['true']).Replace('FROM symbols', 'FROM no_symbols'));
  Assert.AreEqual(0, Hits(LintAll([]), 'review-marker-unused'), 'a rule that failed judges no marker');
  PutRule(RULE_FILE, Format(RULE, ['false']).Replace('TBad%', 'TBadT%'));
  Assert.AreEqual(0, Hits(LintAll([]), 'review-marker-unused'), 'a rule that is off judges no marker');
end;

procedure TDLV290IndexRuleLintTest.Baseline_OnlyNewRows;
begin
  var Base: string:= FFx.P('base.json');
  Assert.IsTrue(LintAll(['--rule', 'own-bad-type', '--write-baseline', Base]).Code in [0, 1]);
  Assert.IsTrue(TFile.Exists(Base), 'the baseline is written');
  Assert.AreEqual(0, LintAll(['--rule', 'own-bad-type', '--baseline', Base]).Code, 'nothing new');
  FFx.Put('src\UC.pas', UNIT_A.Replace('UA', 'UC').Replace('TBadOne', 'TBadNew'));
  Assert.AreEqual(0, FFx.Index(FFx.P('src'), FDb).Code);
  var Ran: TC4Res:= LintAll(['--rule', 'own-bad-type', '--baseline', Base]);
  Assert.AreEqual(1, Ran.Code, Ran.Out);
  Assert.AreEqual(1, Hits(Ran), Ran.Out);
  Assert.Contains(Ran.Out, 'TBadNew is bad');
end;

procedure TDLV290IndexRuleLintTest.Catalog_ExplainSarif;
begin
  FFx.OutOnly:= True;
  var Ran: TC4Res:= FFx.Run(['rules', '--json', '--rule', 'own-bad-type', '--db', FDb]);
  Assert.AreEqual(1, C4Len(Ran.J, 'rules'), Ran.Out);
  var Row: TJSONObject:= C4Objs(Ran.J, 'rules')[0];
  Assert.AreEqual('index-query', C4Str(Row, 'source'));
  Assert.AreEqual('own', C4Str(Row, 'category'));
  Assert.IsTrue(C4IsTrue(Row, 'default_enabled'));
  Ran:= FFx.Run(['explain', 'own-bad-type', '--db', FDb]);
  Assert.AreEqual(0, Ran.Code, Ran.Out);
  Assert.Contains(Ran.Out, 'A type is called bad');
  Ran:= FFx.Run(['lint-all', '--db', FDb, '--library-db', 'none', '--rule', 'own-bad-type', '--format', 'sarif']);
  Assert.Contains(Ran.Out, '"ruleId"');
  Assert.Contains(Ran.Out, 'TBadTwo is bad');
end;

procedure TDLV290IndexRuleLintTest.Failure_NeverStopsTheRun;

  procedure OneNotice(const pJson, pReason: string);
  begin
    PutRule('src\_D-RAG\rules\own-other.dlrule.json', pJson);
    FFx.OutOnly:= True;
    var Ran: TC4Res:= FFx.Run(['lint-all', '--db', FDb, '--library-db', 'none', '--json']);
    FFx.OutOnly:= False;
    Assert.AreEqual(1, C4Cnt(Ran.Out, '"index-rule-failed"'), pReason + ': ' + Ran.Out);
    Assert.Contains(Ran.Out, pReason);
    Assert.AreEqual(2, C4Cnt(Ran.Out, '"own-bad-type"'), 'the good rule reports');
    Assert.AreEqual(2, LintAll(['--rule', 'own-other']).Code, pReason + ': findings may be missing, so not 0');
  end;

const
  HEAD = '{"id":"own-other","title":"other","severity":"error",';
begin
  OneNotice(HEAD + '"sql":"WITH x AS (SELECT 1) DELETE FROM files"}', 'refused: DELETE');
  OneNotice(HEAD + '"sql":"SELECT 1; SELECT 2"}', 'more than one statement');
  OneNotice(HEAD + '"sql":"SELECT path AS file FROM files"}', 'no column');
  OneNotice(HEAD + '"timeout_ms":200,"sql":"WITH RECURSIVE n(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM n) SELECT 1 AS file, count(*) AS line FROM n"}', 'stopped after 200 ms');
  OneNotice(HEAD + '"wrong":1,"sql":"SELECT 1"}', 'unknown key');
  PutRule('src\_D-RAG\rules\own-other.dlrule.json', HEAD + '"enabled":false,"sql":"SELECT 1; SELECT 2"}');
  Assert.DoesNotContain(LintAll([]).Out, 'own-other', 'a broken rule that is off is silent');
  PutRule('src\_D-RAG\rules\own-other.dlrule.json', 'this is no JSON');
  Assert.Contains(LintAll([]).Out, 'own-other.dlrule.json');
end;

procedure TDLV290IndexRuleLintTest.Limits_AreSaid;
begin
  PutRule(RULE_FILE, Format(RULE, ['true']).Replace('"enabled"', '"needs":{"tables":["no_such_table"]},"enabled"'));
  var Ran: TC4Res:= LintAll(['--rule', 'own-bad-type']);
  Assert.AreEqual(0, Ran.Code, Ran.Out);
  Assert.Contains(Ran.Out, 'not run: it needs the table no_such_table');
  PutRule(RULE_FILE, Format(RULE, ['true']).Replace('"enabled"', '"max_rows":1,"enabled"'));
  Ran:= LintAll(['--rule', 'own-bad-type']);
  Assert.AreEqual(1, Ran.Code, Ran.Out);
  Assert.AreEqual(1, Hits(Ran), Ran.Out);
  Assert.Contains(Ran.Out, 'only the first 1 rows');
end;

procedure TDLV290IndexRuleLintTest.Lsp_PublishesTheRow;
begin
  var Pas: string:= FFx.P('src\UA.pas');
  var Open: string:= '{"textDocument":{"uri":' + TT4fRpc.JStr(TT4fRpc.FileUri(Pas)) + ',"languageId":"pascal","version":1,"text":' +
    TT4fRpc.JStr(FFx.Text('src\UA.pas')) + '}}';
  var Session: TT4fRpcResult:= TT4fRpc.LspSession(TT3.Exe, FFx.Work, FDb, [TT4fLspReq.Note('textDocument/didOpen', Open)], []);
  try
    var Pubs: TArray<TJSONObject>:= Session.Notifications('textDocument/publishDiagnostics');
    Assert.IsTrue(Length(Pubs) > 0, 'a publish');
    var Found: Integer:= 0;
    for var D: TJSONValue in TT4s1.Arr(Pubs[High(Pubs)], 'params.diagnostics') do
      if (TT4s1.Str(D, 'code') = 'own-bad-type') and (TT4s1.Str(D, 'message') = 'TBadOne is bad') then Inc(Found);
    Assert.AreEqual(1, Found, 'the row of this file, once');
  finally
    Session.Free;
  end;
end;

procedure TDLV290IndexRuleLintTest.Sample_FindsItsCase(const pRule, pPlace: string);
begin
  FFx.Put('src\UMain.pas', 'unit UMain;'#10'interface'#10'uses UStore, UGoodUnit;'#10'type TMainForm = class(TForm)'#10'  Query1: TFDQuery;'#10'  end;'#10'implementation'#10'end.'#10);
  FFx.Put('src\UMain.dfm', 'object MainForm: TMainForm'#10'  object Query1: TFDQuery'#10'  end'#10'end'#10);
  FFx.Put('src\UData.pas', 'unit UData;'#10'interface'#10'type TDmMain = class(TDataModule)'#10'  Query2: TFDQuery;'#10'  end;'#10'implementation'#10'end.'#10);
  FFx.Put('src\UData.dfm', 'object DmMain: TDmMain'#10'  object Query2: TFDQuery'#10'  end'#10'end'#10);
  FFx.Put('src\Data\UStore.pas', 'unit UStore;'#10'interface'#10'implementation'#10'end.'#10);
  FFx.Put('src\UGoodUnit.pas', 'unit UGoodUnit;'#10'interface'#10'uses UStore;'#10'implementation'#10'end.'#10);
  FFx.Put('src\Services\USvc.pas', 'unit USvc;'#10'interface'#10'procedure Used;'#10'procedure Lonely;'#10'implementation'#10'procedure Hidden;'#10'begin'#10'end;'#10
    + 'procedure Used;'#10'begin'#10'  Hidden;'#10'end;'#10'procedure Lonely;'#10'begin'#10'  Used;'#10'end;'#10'end.'#10);
  FFx.Put('src\USql.pas', 'unit USql;'#10'interface'#10'const'#10'  Other = ''select * from CUSTOMERS'';'#10'  Bad = ''select * from Audit_Log where ID = 1'';'#10
    + '  Word = ''the audit_log is full'';'#10'  // select * from audit_log'#10'implementation'#10'end.'#10);
  var Big: string:= 'unit UBig;'#10'interface'#10'type'#10'  TBig = class'#10;
  for var I: Integer:= 1 to 61 do Big:= Big + Format('    F%d: Integer;'#10, [I]);
  FFx.Put('src\UBig.pas', Big + '  end;'#10'implementation'#10'end.'#10);
  Assert.AreEqual(0, FFx.Index(FFx.P('src'), FDb).Code);
  Assert.AreEqual(0, Hits(LintAll([]), pRule), 'off');
  var Ran: TC4Res:= LintAll(['--rule', pRule]);
  Assert.AreEqual(1, Ran.Code, Ran.Out);
  Assert.AreEqual(1, Hits(Ran, pRule), Ran.Out);
  Assert.Contains(Ran.Out, pPlace + ':');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290IndexRuleLintTest);

end.