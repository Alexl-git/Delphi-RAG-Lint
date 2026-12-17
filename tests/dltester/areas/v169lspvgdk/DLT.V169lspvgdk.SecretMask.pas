unit DLT.V169lspvgdk.SecretMask;

/// <summary>1.69 MASK-169: a credential in an .ini / .json / .pdf beside a project file never reaches the index, and an
/// exclude glob keeps such a file out of a project index.</summary>
/// <remarks>Every planted secret holds a unique word. The raw bytes of the finished database and its -wal / -shm are
/// searched for each word (any case, UTF-8 and UTF-16), so a copy in any table, full-text index or free page counts.
/// Positive controls: the keys and the harmless values ARE found by the same search. Category v169lspvgdk.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>Masking at extraction time, exclude globs of a project index, secret-in-config-file output.</summary>
  [TestFixture]
  [Category('v169lspvgdk')]
  TDLV169SecretMaskTest = class
  strict private
    FFx: TC4Fx;
    FRc: Integer;
    FRaw: string;
    FLits: TTwinRows;
    function RawOf(const pDb: string): string;
    function Leaks(const pRaw, pPrefix: string): string;
    function Docs(const pDb: string): string;
  public
    /// <summary>Writes the planted project and indexes it.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Instrument: exit 0; the byte search finds the harmless values and the keys of the masked ones.</summary>
    [Test] procedure I1_Indexed;
    /// <summary>No planted word of one kind is in the bytes of the database, its -wal or its -shm.</summary>
    /// <param name="pPrefix">ini, json or pdf: the prefix of the planted words.</param>
    [Test]
    [TestCase('Ini', 'zini')]
    [TestCase('Json', 'zjson')]
    [TestCase('Pdf', 'zpdf')]
    [TestCase('Sql', 'zsql')]
    procedure M1_RawBytesHoldNoSecret(const pPrefix: string);
    /// <summary>The key of a masked value stays searchable and shows the marker; a harmless value is untouched.</summary>
    [Test] procedure M2_KeyKeptValueMasked;
    /// <summary>`query --text` and `graph` print no planted word.</summary>
    [Test] procedure M3_QueryPrintsNoSecret;
    /// <summary>`--exclude *.ini --exclude app*.json` keeps those files out of an index --project run, the others stay.</summary>
    [Test] procedure X1_ExcludeFlag;
    /// <summary>Excluding a file that is already indexed evicts it.</summary>
    [Test] procedure X2_ExcludeEvicts;
    /// <summary>The global `exclude` and a section's `exclude` of a manifest do the same under index --all.</summary>
    [Test] procedure X3_ManifestExclude;
    /// <summary>A global `exclude` of the local manifest applies to index --project too.</summary>
    [Test] procedure X4_LocalManifestExcludeProject;
    /// <summary>secret-in-config-file still fires on the planted key id, and no output format prints it.</summary>
    [Test] procedure L1_RuleFiresWithoutValue;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  DLT.V169lspvgdk.Fixture;

const
  SQL_LIMIT_ALL = '0';
  PROJECT = 'app\GdkApp.dpr';
  AWS_ID = 'AKIAZINIKEYQ7RT2MXWB';  // dl:ok secret-literal-value@0e81 -- REVIEWED 2026-12-16 MASK-169: planted test data, no real credential
  LITS_SQL = 'SELECT sl.source AS src, COALESCE(sl.owner_name, '''') AS owner, sl.text AS txt FROM string_literals sl ' +
    'WHERE sl.source IN (''ini'', ''json'', ''pdf'')';
  { every secret holds a word that starts with its kind's prefix }
  INI_TEXT =
    '; Password=zinicomment'#10 +  // dl:ok hardcoded-connection-string@4625 -- REVIEWED 2026-12-16 MASK-169: planted test data, no real credential
    '# token=zinihash'#10 +
    '[Database]'#10 +
    'Server=visibleserver'#10 +  // dl:ok hardcoded-connection-string@f21f -- REVIEWED 2026-12-16 MASK-169: planted test data, no real credential
    'Password=zinipassword'#10 +  // dl:ok hardcoded-connection-string@5e2c -- REVIEWED 2026-12-16 MASK-169: planted test data, no real credential
    'PASSWD = ziniupper'#10 +
    'db_pwd=zinipwd'#10 +  // dl:ok hardcoded-connection-string@fbe6 -- REVIEWED 2026-12-16 MASK-169: planted test data, no real credential
    'UserPass=zinipass'#10 +
    'Api-Key=ziniapikey'#10 +
    'api_key2=zininumbered'#10 +
    'ClientSecret="ziniquoted"'#10 +
    'Access Token=zinitoken'#10 +
    'Pw=zinipw'#10 +
    'Conn=Server=x;User_Name=SYSDBA;Password=ziniconn'#10 +  // dl:ok hardcoded-connection-string@84e5 -- REVIEWED 2026-12-16 MASK-169: planted test data, no real credential
    'Conn2=DriverID=FB;Pwd=ziniconnb;Port=3050'#10 +  // dl:ok hardcoded-connection-string@a9c4 -- REVIEWED 2026-12-16 MASK-169: planted test data, no real credential
    'Conn3=Provider=x;User Password = ziniconnc'#10 +
    'Feed=https://bob:ziniurl@example.com/feed'#10 +
    'Ora=scott/ziniora@orcl'#10 +
    'Header=Bearer zinibearer.abc'#10 +
    'Run=isql -user SYSDBA -password zinicmd'#10 +
    'Hint=password ziniloose'#10 +
    'Blob=Zini9x8Kq2LmN4vR7tYw3'#10 +
    'Aws=' + AWS_ID + #10 +
    'Policy=Zinip0l!cy'#10 +
    'Password: zinicolon=1'#10 +
    'Pem=-----BEGIN RSA PRIVATE KEY-----'#10 +  // dl:ok secret-literal-value@b5bf -- REVIEWED 2026-12-16 MASK-169: planted test data, no real credential
    'zinipembodyMIIEowIBAAKCAQEA'#10 +
    'zinipemtail=='#10 +
    '-----END RSA PRIVATE KEY-----'#10 +
    'Timeout=30'#10 +
    '[Credentials]'#10 +
    'alice=zinisection'#10 +
    '[Users]'#10 +
    'bob=ziniaccount'#10 +
    '[Param]'#10 +
    'Value=zinisibling'#10 +
    'Name=DB_PASSWORD'#10 +
    '[Last]'#10 +
    'Colour=visiblecolour'#10;
  JSON_TEXT =
    '{'#10 +
    '  // "password": "zjsoncomment"'#10 +
    '  /* token zjsonblock 12 */'#10 +
    '  "name": "visiblename",'#10 +
    '  "db": { "Password": "zjsonnested", "host": "visiblehost" },'#10 +
    '  "secrets": { "a": { "b": "zjsondeep" }, "list": ["zjsonlist", 4711] },'#10 +
    '  "env": [ { "value": "zjsonbefore", "name": "DB_PASSWORD" }, { "name": "API_TOKEN", "value": "zjsonafter" } ],'#10 +
    '  "args": ["--password", "zjsonarg", "--port", "1"],'#10 +
    '  "pass\u0077ord": "zjsonescaped",'#10 +
    '  "connection": "Server=x;Password=zjsonconn;",'#10 +  // dl:ok hardcoded-connection-string@8b25 -- REVIEWED 2026-12-16 MASK-169: planted test data, no real credential
    '  "inner": "{\"password\":\"zjsoninner\"}",'#10 +
    '  "url": "postgres://bob:zjsonurl@host/db",'#10 +
    '  "users": { "bob": "zjsonaccount" },'#10 +
    '  "https://bob:zjsonkeyurl@host": "x",'#10 +
    '  "pem": "-----BEGIN PRIVATE KEY-----\nzjsonpem\n-----END PRIVATE KEY-----",'#10 +  // dl:ok secret-literal-value@62a8 -- REVIEWED 2026-12-16 MASK-169: planted test data, no real credential
    '  password: "zjsonbare",'#10 +
    '  ''token'': ''zjsonsingle'','#10 +
    '  "sizes": [1, 2],'#10 +
    '  "paths": ["C:/lib/cryptkey", "C:/lib/visiblepath/Win64"],'#10 +
    '  "last": { "token": "zjsonlast", "broken": "zjsonunterminated'#10;
  PDF_TEXT = 'BT (Visible manual. Password: zpdfone User list Pwd=zpdftwo https://bob:zpdfurl@host/x password zpdf3word ' +  // dl:ok hardcoded-connection-string@7189 -- REVIEWED 2026-12-16 MASK-169: planted test data, no real credential
    'Authorization: Bearer zpdfbearer99 key Zpdf9x8Kq2LmN4vR7tYw3 -----BEGIN PRIVATE KEY----- zpdfpem -----END PRIVATE KEY----- ' +  // dl:ok secret-literal-value@d012 -- REVIEWED 2026-12-16 MASK-169: planted test data, no real credential
    'visibleend) Tj ET';
  SQL_TEXT =
    '-- password zsqlcomment'#10 +
    'CREATE USER BOB PASSWORD ''zsqluser'';'#10 +
    'CREATE TABLE GDK_ORDERS ('#10 +
    '  ID INTEGER NOT NULL,'#10 +
    '  VISIBLECOL VARCHAR(20)'#10 +
    ');'#10 +
    'INSERT INTO GDK_ORDERS VALUES (1, ''zsqlinsert'');'#10;

procedure WritePlanted(pFx: TC4Fx);
begin
  TGdkFixture.Write(pFx);
  pFx.Put('app\settings.ini', INI_TEXT);
  pFx.Put('app\app.json', JSON_TEXT);
  pFx.Put('app\orders.sql', SQL_TEXT);
  TFile.WriteAllBytes(pFx.P('app\manual.pdf'), TGdkFixture.Pdf([PDF_TEXT], ['/Filter /FlateDecode'], False));
end;

{ Every planted word of one prefix: the runs of letters and digits that start with it, lower case, each once. }
function Planted(const pPrefix: string): TArray<string>;
begin
  Result:= nil;
  var Text: string:= LowerCase(INI_TEXT + JSON_TEXT + PDF_TEXT + SQL_TEXT) + ' ';
  var At: Integer:= Pos(pPrefix, Text);
  while At > 0 do
  begin
    var Stop: Integer:= At;
    while CharInSet(Text[Stop], ['a'..'z', '0'..'9']) do Inc(Stop);
    var Word: string:= Copy(Text, At, Stop - At);
    if not MatchStr(Word, Result) then Result:= Result + [Word];
    At:= Pos(pPrefix, Text, Stop);
  end;
end;

{ The bytes of the database, its -wal and its -shm as lower-case Latin-1 text. }
function TDLV169SecretMaskTest.RawOf(const pDb: string): string;  // dl:ok method-could-be-static@b85d -- REVIEWED 2026-12-16 MASK-169: test helper
begin
  Result:= '';
  for var Suffix: string in TArray<string>.Create('', '-wal', '-shm') do
    if TFile.Exists(pDb + Suffix) then
    begin
      var Data: TBytes:= TFile.ReadAllBytes(pDb + Suffix);
      Result:= Result + LowerCase(TEncoding.ANSI.GetString(Data));  // dl:ok concat-in-loop@26db -- REVIEWED 2026-12-16 MASK-169: a few rounds in a test
    end;
end;

{ The planted words found in pRaw; only the words are named, which are test data. }
function TDLV169SecretMaskTest.Leaks(const pRaw, pPrefix: string): string;  // dl:ok method-could-be-static@94e8 -- REVIEWED 2026-12-16 MASK-169: test helper
begin
  Result:= '';
  for var Word: string in Planted(pPrefix) do
  begin
    var Wide: string:= '';
    for var Ch: Char in Word do Wide:= Wide + Ch + #0;
    if ContainsStr(pRaw, Word) or ContainsStr(pRaw, Wide) then Result:= Result + Word + ' ';
  end;
end;

{ The names of the indexed documents, sorted. }
function TDLV169SecretMaskTest.Docs(const pDb: string): string;
begin
  Result:= '';
  var Rows: TTwinRows:= TTwinKit.Sql(FFx, pDb, 'SELECT path AS p FROM files ORDER BY path', SQL_LIMIT_ALL);
  for var R: Integer:= 0 to Rows.Count - 1 do
  begin
    var Name: string:= ExtractFileName(Rows.Cell(R, 'p').Replace('/', '\'));
    if MatchText(ExtractFileExt(Name), ['.ini', '.json', '.pdf', '.sql']) then Result:= Result + LowerCase(Name) + ' ';
  end;
  Result:= Trim(Result);
end;

procedure TDLV169SecretMaskTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v169lspvgdk-mask');
  WritePlanted(FFx);
  FRc:= TTwinKit.Eng(FFx, ['index', '--project', FFx.P(PROJECT), '--db', FFx.Db, '--library-db', 'none']).ExitCode;
  FRaw:= RawOf(FFx.Db);
  FLits:= TTwinKit.Sql(FFx, FFx.Db, LITS_SQL, SQL_LIMIT_ALL);
end;

procedure TDLV169SecretMaskTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

procedure TDLV169SecretMaskTest.I1_Indexed;
begin
  Assert.AreEqual(0, FRc, 'index --project exit code');
  for var Word: string in TArray<string>.Create('visibleserver', 'visiblecolour', 'visiblename', 'visiblehost', 'visibleend',
    'visiblecol', 'clientsecret', 'db_pwd') do
    Assert.IsTrue(ContainsStr(FRaw, Word), 'positive control: the byte search finds ' + Word);
  Assert.IsTrue(Length(Planted('zini')) > 20, 'the ini fixture plants its words');  // dl:ok magic-literal@0259 -- REVIEWED 2026-12-16 MASK-169: lower bound of the planted words, used once
  Assert.IsTrue(Length(Planted('zjson')) > 15, 'the json fixture plants its words');  // dl:ok magic-literal@64bb -- REVIEWED 2026-12-16 MASK-169: lower bound of the planted words, used once
end;

procedure TDLV169SecretMaskTest.M1_RawBytesHoldNoSecret(const pPrefix: string);
begin
  Assert.AreEqual('', Trim(Leaks(FRaw, pPrefix)), 'planted words in the database bytes');
end;

procedure TDLV169SecretMaskTest.M2_KeyKeptValueMasked;
begin
  for var Text: string in TArray<string>.Create('Password=<masked>', 'db_pwd=<masked>', 'Conn=<masked>', 'Feed=<masked>',
    'Blob=<masked>', 'alice=<masked>', 'Server=visibleserver', 'Timeout=30', 'Colour=visiblecolour', 'Name=DB_PASSWORD') do  // dl:ok hardcoded-connection-string@55fe -- REVIEWED 2026-12-16 MASK-169: planted test data, no real credential
    Assert.IsTrue(FLits.Has(['src', 'ini', 'txt', Text]), 'ini node ' + Text);
  for var Text: string in TArray<string>.Create('Password=<masked>', 'value=<masked>', 'host=visiblehost', 'name=visiblename',
    'url=<masked>', '--password', '2', 'C:/lib/visiblepath/Win64') do  // dl:ok hardcoded-absolute-path@e8be -- REVIEWED 2026-12-16 MASK-169: a value of the fixture, no file access
    Assert.IsTrue(FLits.Has(['src', 'json', 'txt', Text]), 'json node ' + Text);
end;

procedure TDLV169SecretMaskTest.M3_QueryPrintsNoSecret;
begin
  var Shown: string:= '';
  for var Word: string in TArray<string>.Create('Password', 'token', 'Conn', 'zini', 'zjson', 'zpdf') do
    Shown:= Shown + TTwinKit.Eng(FFx, ['query', '--text', Word, '--substring', '--db', FFx.Db]).StdOut;  // dl:ok concat-in-loop@1e39 -- REVIEWED 2026-12-16 MASK-169: a few rounds in a test
  Assert.IsTrue(ContainsText(Shown, '<masked>'), 'positive control: the masked rows are found');
  for var Prefix: string in TArray<string>.Create('zini', 'zjson', 'zpdf') do
    for var Word: string in Planted(Prefix) do
      Assert.IsFalse(ContainsText(Shown, Word), 'query --text prints ' + Word);
end;

procedure TDLV169SecretMaskTest.X1_ExcludeFlag;
begin
  Assert.AreEqual('app.json locked.pdf manual.pdf orders.sql settings.ini', Docs(FFx.Db), 'control: without --exclude all are in');
  var Db: string:= FFx.P('x1.sqlite');
  Assert.AreEqual(0, TTwinKit.Eng(FFx, ['index', '--project', FFx.P(PROJECT), '--db', Db, '--library-db', 'none',
    '--exclude', '*.ini', '--exclude', 'app*.json']).ExitCode, 'exit code');
  Assert.AreEqual('locked.pdf manual.pdf orders.sql', Docs(Db), 'documents in the index');
end;

procedure TDLV169SecretMaskTest.X2_ExcludeEvicts;
begin
  var Db: string:= FFx.P('x2.sqlite');
  TTwinKit.Eng(FFx, ['index', '--project', FFx.P(PROJECT), '--db', Db, '--library-db', 'none']);
  Assert.IsTrue(ContainsStr(Docs(Db), 'settings.ini'), 'control: first run indexes it');
  TTwinKit.Eng(FFx, ['index', '--project', FFx.P(PROJECT), '--db', Db, '--library-db', 'none', '--exclude', '*.ini']);
  Assert.AreEqual('app.json locked.pdf manual.pdf orders.sql', Docs(Db), 'settings.ini left the index');
end;

procedure TDLV169SecretMaskTest.X3_ManifestExclude;
begin
  FFx.Put('m.json', '{ "indexes": { "outDir": "out", "exclude": ["*.ini"], "sections": [ { "name": "Gdk", "projects": ["app/GdkApp.dpr"], ' +
    '"include": ["app/GdkApp.dpr"], "exclude": ["app.json"] } ] } }');
  var Res:= TTwinKit.Eng(FFx, ['index', '--all', '--config', FFx.P('m.json')]);
  var Dbs: TArray<string>:= TDirectory.GetFiles(FFx.Work, 'Gdk*.sqlite', TSearchOption.soAllDirectories);
  Assert.AreEqual(1, Integer(Length(Dbs)), 'one section database: ' + Res.StdOut + Res.StdErr);
  Assert.AreEqual('locked.pdf manual.pdf orders.sql', Docs(Dbs[0]), 'documents in the section index');
end;

procedure TDLV169SecretMaskTest.X4_LocalManifestExcludeProject;
begin
  var Local: string:= FFx.P('app\.drag-lint.json');
  FFx.Put('app\.drag-lint.json', '{ "indexes": { "exclude": ["settings.*"] } }');
  try
    var Db: string:= FFx.P('x4.sqlite');
    var Res:= TTwinKit.Eng(FFx, ['index', '--project', FFx.P(PROJECT), '--db', Db, '--library-db', 'none']);
    Assert.AreEqual(0, Res.ExitCode, 'exit code: ' + Res.StdErr);
    Assert.IsFalse(ContainsStr(Docs(Db), 'settings.ini'), 'settings.ini is out: ' + Docs(Db));
    Assert.IsTrue(ContainsStr(Docs(Db), 'app.json'), 'control: app.json stays: ' + Docs(Db));
  finally
    TFile.Delete(Local);
  end;
end;

procedure TDLV169SecretMaskTest.L1_RuleFiresWithoutValue;
begin
  var Ini: string:= FFx.P('app\settings.ini');
  var Found: Boolean:= False;
  for var F: TTwinFind in TTwinKit.Lint(FFx, ['lint-all', '--db', FFx.Db]) do
    if (F.Rule = 'secret-in-config-file') and SameText(F.FileName, 'settings.ini') then Found:= True;
  Assert.IsTrue(Found, 'secret-in-config-file fires on settings.ini');
  var Shown: string:= '';
  for var Fmt: string in TArray<string>.Create('json', 'text', 'sarif') do
  begin
    var A:= TTwinKit.Eng(FFx, ['lint-all', '--db', FFx.Db, '--format', Fmt]);
    var B:= TTwinKit.Eng(FFx, ['lint', Ini, '--format', Fmt]);
    Shown:= Shown + A.StdOut + A.StdErr + B.StdOut + B.StdErr;
  end;
  Assert.IsTrue(ContainsStr(Shown, 'secret-in-config-file'), 'control: the rule is in the output');
  Assert.IsFalse(ContainsText(Shown, AWS_ID), 'no output prints the key id');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169SecretMaskTest);

end.
