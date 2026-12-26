unit DLT.V290QRule29.Hostile;

/// <summary>A rule file from a foreign project can only read the index, and `rule-check` says what is wrong with it.</summary>
/// <remarks>Category v290qrule29.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Hostile and broken rule files.</summary>
  [TestFixture]
  [Category('v290qrule29')]
  TDLV290RuleFileTest = class
  private
    FFx: TC4Fx;
    FDb: string;
    FDbHash: string;
    function Check(const pJson: string): TC4Res;
    function CheckSql(const pSql: string; const pMore: string = ''): TC4Res;
    procedure Refused(const pRan: TC4Res; const pReason: string);
  public
    [SetupFixture] procedure SetupFixture;
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Each statement is refused with its reason, and the index file keeps its bytes.</summary>
    [Test]
    [TestCase('update', 'UPDATE files SET path = 1|one SELECT', '|')]
    [TestCase('with-delete', 'WITH x AS (SELECT 1) DELETE FROM files|refused: DELETE', '|')]
    [TestCase('with-insert', 'WITH x AS (SELECT 1) INSERT INTO schema_meta VALUES (1, 2)|refused: INSERT', '|')]
    [TestCase('two', 'SELECT path AS file, 1 AS line FROM files; DROP TABLE files|more than one statement', '|')]
    [TestCase('attach', 'ATTACH ''other.sqlite'' AS o|one SELECT', '|')]
    [TestCase('attach-comment', '/* SELECT */ -- SELECT~ATTACH ''other.sqlite'' AS o|one SELECT', '|')]
    [TestCase('vacuum-into', 'VACUUM INTO ''copy.sqlite''|one SELECT', '|')]
    [TestCase('pragma', 'PRAGMA journal_mode = DELETE|one SELECT', '|')]
    [TestCase('pragma-table', 'SELECT name AS file, 1 AS line FROM pragma_database_list|refused', '|')]
    [TestCase('pragma-count', 'SELECT 1 AS file, count(*) AS line FROM pragma_database_list|refused', '|')]
    [TestCase('begin', 'BEGIN EXCLUSIVE|one SELECT', '|')]
    [TestCase('explain', 'EXPLAIN SELECT 1|one SELECT', '|')]
    [TestCase('extension', 'SELECT load_extension(''evil'') AS file, 1 AS line|load_extension', '|')]
    [TestCase('readfile', 'SELECT readfile(''secret.txt'') AS file, 1 AS line|readfile', '|')]
    [TestCase('writefile', 'SELECT writefile(''out.txt'', 1) AS file, 1 AS line|writefile', '|')]
    [TestCase('fsdir', 'SELECT name AS file, 1 AS line FROM fsdir(''.'')|fsdir', '|')]
    [TestCase('dbstat', 'SELECT 1 AS file, count(*) AS line FROM dbstat|dbstat', '|')]
    [TestCase('randomblob', 'SELECT randomblob(900000000) AS file, 1 AS line|randomblob', '|')]
    [TestCase('unknown-function', 'SELECT sqlite_version() AS file, 1 AS line|refused: FUNCTION', '|')]
    [TestCase('huge-value', 'SELECT replace(printf(''%.*c'', 900000, ''a''), ''a'', ''bbbb'') AS file, 1 AS line|too big', '|')]
    [TestCase('instr-3', 'SELECT path AS file, instr(path, ''a'', 1) AS line FROM files|instr', '|')]
    [TestCase('instr-4', 'SELECT path AS file, instr(path, ''a'', 1, 1) AS line FROM files|instr', '|')]
    [TestCase('no-line', 'SELECT path AS file FROM files|no column "line"', '|')]
    [TestCase('no-file', 'SELECT 1 AS line|no column "file"', '|')]
    [TestCase('wrong-table', 'SELECT path AS file, 1 AS line FROM nothing_here|nothing_here', '|')]
    [TestCase('empty', ' -- nothing|refused', '|')]
    procedure Statement_IsRefused(const pSql, pReason: string);
    /// <summary>A query without an end is stopped at the limit of the rule, and the answer says so.</summary>
    [Test] procedure Statement_WithoutEndIsStopped;
    /// <summary>One call of a function on two long texts, which SQLite itself cannot interrupt, is stopped too.</summary>
    [Test]
    [TestCase('trim', 'trim(a, b)', ';')]
    [TestCase('ltrim', 'ltrim(a, b)', ';')]
    [TestCase('rtrim', 'rtrim(a, b)', ';')]
    [TestCase('instr', 'instr(a, substr(a, 400000) || ''x'')', ';')]
    [TestCase('replace', 'replace(a, substr(a, 400000) || ''x'', '''')', ';')]
    procedure Function_OnLongTextsIsStopped(const pCall: string);
    /// <summary>The five functions answer as those of SQLite do.</summary>
    [Test] procedure Function_AnswersStay;
    /// <summary>Past max_rows nothing is read, and the answer says so.</summary>
    [Test] procedure Rows_AreCapped;
    /// <summary>A row that names a file outside the index, or no line, is no finding.</summary>
    [Test] procedure Rows_OutsideTheIndexAreLeftOut;
    /// <summary>Control characters of a value do not reach the console, and {name} in a value is not filled in.</summary>
    [Test] procedure Message_IsCleaned;
    /// <summary>What a rule needs still works: WITH, windows, JSON, dates and the text index.</summary>
    [Test]
    [TestCase('with', 'WITH u AS (SELECT path FROM files) SELECT path AS file, (SELECT count(*) FROM u) AS line FROM u', '|')]
    [TestCase('window', 'SELECT path AS file, row_number() OVER (ORDER BY path) AS line FROM files', '|')]
    [TestCase('json', 'SELECT f.path AS file, j.value AS line FROM files f, json_each(''[1]'') j', '|')]
    [TestCase('match', 'SELECT f.path AS file, l.start_line AS line FROM string_fts s JOIN string_literals l ON l.id = s.rowid JOIN files f ON f.id = l.file_id WHERE string_fts MATCH ''hello''', '|')]
    [TestCase('semicolon', 'SELECT path AS file, 1 AS line, strftime(''%Y'', ''now'') AS message FROM files;', '|')]
    procedure Statement_Works(const pSql: string);
    /// <summary>A file that breaks the format is refused with its reason.</summary>
    [Test]
    [TestCase('no-json', 'hello|JSON', '|')]
    [TestCase('array', '[]|no JSON object', '|')]
    [TestCase('no-id', '{"title":"t","severity":"hint","sql":"SELECT 1"}|"id" is missing', '|')]
    [TestCase('id-path', '{"id":"..\\x","title":"t","severity":"hint","sql":"SELECT 1"}|"id" must', '|')]
    [TestCase('id-taken', '{"id":"unused-global","title":"t","severity":"hint","sql":"SELECT 1"}|belongs to a rule of drag-lint', '|')]
    [TestCase('severity', '{"id":"r","title":"t","severity":"fatal","sql":"SELECT 1"}|"severity" must', '|')]
    [TestCase('typo', '{"id":"r","title":"t","severity":"hint","enabeld":false,"sql":"SELECT 1"}|unknown key "enabeld"', '|')]
    [TestCase('twice', '{"id":"r","title":"t","severity":"hint","sql":"SELECT 1","sql":"SELECT 2"}|twice', '|')]
    [TestCase('both', '{"id":"r","title":"t","severity":"hint","sql":"SELECT 1","sql_file":"a.sql"}|one of the two', '|')]
    [TestCase('timeout', '{"id":"r","title":"t","severity":"hint","sql":"SELECT 1","timeout_ms":999999}|"timeout_ms" must', '|')]
    [TestCase('up', '{"id":"r","title":"t","severity":"hint","sql_file":"..\\secret.sql"}|without a path', '|')]
    [TestCase('slash', '{"id":"r","title":"t","severity":"hint","sql_file":"../secret.sql"}|without a path', '|')]
    [TestCase('drive', '{"id":"r","title":"t","severity":"hint","sql_file":"C:secret.sql"}|without a path', '|')]
    [TestCase('stream', '{"id":"r","title":"t","severity":"hint","sql_file":"good.sql:x.sql"}|without a path', '|')]
    [TestCase('device', '{"id":"r","title":"t","severity":"hint","sql_file":"CON.sql"}|not in the folder', '|')]
    [TestCase('other-type', '{"id":"r","title":"t","severity":"hint","sql_file":"secret.txt"}|name of a .sql file', '|')]
    procedure File_IsRefused(const pJson, pReason: string);
    /// <summary>A file of brackets alone does not end the program.</summary>
    [Test] procedure File_DeepNesting;
    /// <summary>A file of more than 64 KB is not read.</summary>
    [Test] procedure File_TooLarge;
    /// <summary>The query may stand in a .sql file beside the rule.</summary>
    [Test] procedure File_SqlBesideIt;
    /// <summary>An index without a needed table or schema: not run, exit code 2, the reason names it.</summary>
    [Test]
    [TestCase('table', '{"tables":["no_such_table"]}|no_such_table', '|')]
    [TestCase('schema', '{"schema":9999}|9999', '|')]
    procedure Needs_AreNamed(const pNeeds, pMissing: string);
    /// <summary>No file and no index: usage errors, exit code 2.</summary>
    [Test] procedure Usage_Refusals;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Diagnostics,
  System.Hash,
  System.JSON;

const
  RULE = 'folder\r.dlrule.json';
  GOOD_SQL = 'SELECT path AS file, 1 AS line FROM files';

procedure TDLV290RuleFileTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('qrule29h');
  FFx.Put('src\UOne.pas', 'unit UOne;'#10'interface'#10'const'#10'  Greeting = ''hello world'';'#10'implementation'#10'end.'#10);
  FFx.Put('secret.sql', GOOD_SQL);
  FFx.Put('folder\secret.txt', GOOD_SQL);
  FFx.Put('folder\good.sql', GOOD_SQL);
  FDb:= FFx.P('i.sqlite');
  var Ran: TC4Res:= FFx.Index(FFx.P('src'), FDb);
  Assert.AreEqual(0, Ran.Code, Ran.Out);
  FDbHash:= THashSHA2.GetHashStringFromFile(FDb);
end;

procedure TDLV290RuleFileTest.TearDownFixture;
begin
  FFx.Free;
end;

function TDLV290RuleFileTest.Check(const pJson: string): TC4Res;
begin
  FFx.Put(RULE, pJson);
  Result:= FFx.Run(['rule-check', FFx.P(RULE), '--db', FDb]);
end;

function TDLV290RuleFileTest.CheckSql(const pSql, pMore: string): TC4Res;
begin
  var Doc: TJSONObject:= TJSONObject.Create;
  try
    Doc.AddPair('id', 'own-test').AddPair('title', 'a title').AddPair('severity', 'warning').AddPair('sql', pSql);
    var Text: string:= Doc.ToJSON;
    Result:= Check(Copy(Text, 1, Length(Text) - 1) + (if pMore = '' then '' else ',' + pMore) + '}');
  finally
    Doc.Free;
  end;
end;

procedure TDLV290RuleFileTest.Refused(const pRan: TC4Res; const pReason: string);
begin
  Assert.AreEqual(1, pRan.Code, pRan.Out);
  Assert.Contains(pRan.Out, pReason);
  Assert.DoesNotContain(pRan.Out, ' works: ');
end;

procedure TDLV290RuleFileTest.Statement_IsRefused(const pSql, pReason: string);
begin
  Refused(CheckSql(pSql.Replace('~', #10)), pReason);
  Assert.AreEqual(FDbHash, THashSHA2.GetHashStringFromFile(FDb), 'the index keeps its bytes');
  for var Made: string in ['other.sqlite', 'copy.sqlite', 'out.txt'] do
    Assert.IsFalse(TFile.Exists(FFx.P(Made)), Made + ' must not be made');
end;

procedure TDLV290RuleFileTest.Statement_WithoutEndIsStopped;
begin
  Refused(CheckSql('WITH RECURSIVE n(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM n) SELECT ''x'' AS file, count(*) AS line FROM n', '"timeout_ms":300'),
    'stopped after 300 ms');
end;

procedure TDLV290RuleFileTest.Function_OnLongTextsIsStopped(const pCall: string);
begin
  var Clock: TStopwatch:= TStopwatch.StartNew;
  Refused(CheckSql('SELECT path AS file, 1 AS line, ' + pCall + ' AS message FROM (SELECT path, printf(''%.*c'', 900000, ''a'') AS a, printf(''%.*c'', 900000, ''b'') || ''a'' AS b FROM files)',
    '"timeout_ms":300'), 'stopped after 300 ms');
  Assert.IsTrue(Clock.ElapsedMilliseconds < 20000, Format('it took %d ms', [Clock.ElapsedMilliseconds])); { the built-in ones need minutes }
end;

procedure TDLV290RuleFileTest.Function_AnswersStay;
const
  CASES: array[0..20] of string = ('instr(''a'' || char(228) || ''bc'', ''c'')=4', 'instr(''abc'', '''')=1', 'instr(''abc'', ''z'')=0', 'instr(1234, 34)=3',
    'instr(x''0102'', x''02'')=2', 'coalesce(instr(NULL, ''a''), ''null'')=null', 'replace(''a-b-c'', ''-'', ''++'')=a++b++c', 'replace(''aaa'', ''a'', '''')=',
    'replace(''aaaa'', ''aa'', ''b'')=bb', 'replace(''abc'', '''', ''z'')=abc', 'coalesce(replace(''a'', ''a'', NULL), ''null'')=null', 'replace(''abab'', ''b'', ''bb'')=abbabb',
    'trim(''  x '')=x', 'trim(''xxabyy'', ''xy'')=ab', 'ltrim(''xax'', ''x'')=ax', 'rtrim(''xax'', ''x'')=xa', 'trim('''')=', 'trim(''xx'', ''x'')=', 'trim(''ab'', '''')=ab',
    'length(trim(char(228) || ''q'' || char(228), char(228)))=1', 'coalesce(trim(''a'', NULL), ''null'')=null');
begin
  for var OneCase: string in CASES do
  begin
    var At: Integer:= LastDelimiter('=', OneCase);
    var Ran: TC4Res:= CheckSql('SELECT path AS file, 1 AS line, ''<'' || ' + Copy(OneCase, 1, At - 1) + ' || ''>'' AS message FROM files');
    Assert.AreEqual(0, Ran.Code, OneCase + ': ' + Ran.Out);
    Assert.Contains(Ran.Out, 'own-test: <' + Copy(OneCase, At + 1, MaxInt) + '>', OneCase);
  end;
end;

procedure TDLV290RuleFileTest.Rows_AreCapped;
begin
  var Ran: TC4Res:= CheckSql('WITH RECURSIVE n(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM n) SELECT f.path AS file, n.i AS line FROM n, files f', '"max_rows":7');
  Assert.AreEqual(0, Ran.Code, Ran.Out);
  Assert.Contains(Ran.Out, '7 row(s)');
  Assert.Contains(Ran.Out, 'only the first 7 rows');
end;

procedure TDLV290RuleFileTest.Rows_OutsideTheIndexAreLeftOut;
begin
  var Ran: TC4Res:= CheckSql('SELECT ''' + FFx.P('secret.sql') + ''' AS file, 1 AS line UNION ALL SELECT path, 0 FROM files UNION ALL SELECT path, NULL FROM files UNION ALL SELECT path, 4 FROM files');
  Assert.AreEqual(0, Ran.Code, Ran.Out);
  Assert.Contains(Ran.Out, '1 row(s)');
  Assert.Contains(Ran.Out, '3 row(s) are left out');
  Assert.Contains(Ran.Out, 'UOne.pas:4:1');
end;

procedure TDLV290RuleFileTest.Message_IsCleaned;
begin
  var Ran: TC4Res:= CheckSql('SELECT path AS file, 1 AS line, char(27) || ''[2J{line}'' || char(10) || ''next'' AS note FROM files', '"message":"see {note} at {line} {none}"');
  Assert.AreEqual(0, Ran.Code, Ran.Out);
  Assert.DoesNotContain(Ran.Out, #27);
  Assert.Contains(Ran.Out, 'see [2J{line} next at 1 {none}');
end;

procedure TDLV290RuleFileTest.Statement_Works(const pSql: string);
begin
  var Ran: TC4Res:= CheckSql(pSql);
  Assert.AreEqual(0, Ran.Code, Ran.Out);
  Assert.Contains(Ran.Out, 'rule own-test works: 1 row(s)');
end;

procedure TDLV290RuleFileTest.File_IsRefused(const pJson, pReason: string);
begin
  Refused(Check(pJson), pReason);
end;

procedure TDLV290RuleFileTest.File_DeepNesting;
begin
  Refused(Check(StringOfChar('[', 60000)), 'nest deeper');
end;

procedure TDLV290RuleFileTest.File_TooLarge;
begin
  Refused(CheckSql(GOOD_SQL + StringOfChar(' ', 70000)), 'larger than');
end;

procedure TDLV290RuleFileTest.File_SqlBesideIt;
begin
  var Ran: TC4Res:= Check('{"id":"own-test","title":"t","severity":"hint","sql_file":"good.sql"}');
  Assert.AreEqual(0, Ran.Code, Ran.Out);
  Assert.Contains(Ran.Out, '1 row(s)');
end;

procedure TDLV290RuleFileTest.Needs_AreNamed(const pNeeds, pMissing: string);
begin
  var Ran: TC4Res:= CheckSql(GOOD_SQL, '"needs":' + pNeeds);
  Assert.AreEqual(2, Ran.Code, Ran.Out);
  Assert.Contains(Ran.Out, 'not run');
  Assert.Contains(Ran.Out, pMissing);
end;

procedure TDLV290RuleFileTest.Usage_Refusals;
begin
  FFx.Put(RULE, '{"id":"own-test","title":"t","severity":"hint","sql":"' + GOOD_SQL + '"}');
  Assert.AreEqual(2, FFx.Run(['rule-check']).Code);
  Assert.AreEqual(2, FFx.Run(['rule-check', FFx.P('secret.sql'), '--db', FDb]).Code);
  Assert.AreEqual(2, FFx.Run(['rule-check', FFx.P(RULE)]).Code);
  Assert.AreEqual(2, FFx.Run(['rule-check', FFx.P(RULE), '--db', FFx.P('none.sqlite')]).Code);
  Assert.IsFalse(TFile.Exists(FFx.P('none.sqlite')));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290RuleFileTest);

end.
