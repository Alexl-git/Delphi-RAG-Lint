unit DLT.V210ruleschema.SchemaRules;

/// <summary>The SQL query, procedure and table rules of 2.1 on tests\fixtures\v210\schema, in .sql files and Pascal strings.</summary>
/// <remarks>A fixture line that must report carries "FIRE rule"; the findings of a run must be exactly those lines, so every
/// other line of the fixture is a negative case (a joined or one-row table, a key added in another script, a handler that logs,
/// a computed part). The engine is spawned. Category v210ruleschema.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The nine rules against the marked fixtures.</summary>
  [TestFixture]
  [Category('v210ruleschema')]
  TDLV210SchemaRulesTest = class
  strict private
    FDir: string;
    function Run(const pArgs: array of string): TArray<string>;
    function Marked(const pFile, pRule: string): TArray<string>;
    function OfRule(const pLines: TArray<string>; const pRule: string): TArray<string>;
    procedure CheckMarks(const pFile, pRule: string);
  public
    /// <summary>Copies the fixtures to a scratch folder and indexes them.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>In a script each rule reports exactly its marked lines.</summary>
    /// <param name="pFile">The script.</param>
    /// <param name="pRule">The rule.</param>
    [Test]
    [TestCase('Random', 'Query.sql,sql-random-order')]
    [TestCase('Join', 'Query.sql,sql-join-without-condition')]
    [TestCase('ListSearch', 'Query.sql,sql-list-in-column')]
    [TestCase('NoKey', 'Tables.sql,sql-table-without-primary-key')]
    [TestCase('DateKey', 'Tables.sql,sql-date-primary-key')]
    [TestCase('NoForeignKey', 'Tables.sql,sql-foreign-key-missing')]
    [TestCase('ListColumn', 'Tables.sql,sql-list-in-column')]
    [TestCase('Hidden', 'Procs.sql,sql-hidden-exception')]
    [TestCase('Unused', 'Procs.sql,sql-unused-variable')]
    [TestCase('Cursor', 'Procs.sql,sql-cursor-not-closed')]
    [TestCase('AfterBlock', 'Procs.sql,sql-table-without-primary-key')]
    procedure ScriptMarkedLinesOnly(const pFile, pRule: string);
    /// <summary>In a unit each rule reports exactly its marked lines; a query the program may still extend is silent.</summary>
    /// <param name="pRule">The rule.</param>
    [Test]
    [TestCase('Random', 'sql-random-order')]
    [TestCase('Join', 'sql-join-without-condition')]
    [TestCase('ListSearch', 'sql-list-in-column')]
    [TestCase('NoKey', 'sql-table-without-primary-key')]
    [TestCase('DateKey', 'sql-date-primary-key')]
    [TestCase('Hidden', 'sql-hidden-exception')]
    [TestCase('Unused', 'sql-unused-variable')]
    procedure UnitMarkedLinesOnly(const pRule: string);
    /// <summary>lint-all reads the scripts beside the sources together: a key in Keys.sql counts for Tables.sql.</summary>
    [Test] procedure LintAllReadsScriptsTogether;
    /// <summary>The key of a table is missing when the script with the key is not there.</summary>
    [Test] procedure KeyScriptGoneReports;
    /// <summary>lint-all does not report a table whose key the project's field repository knows.</summary>
    [Test] procedure RepositoryKeySilences;
    /// <summary>A plain lint runs the rules that are ON only.</summary>
    [Test] procedure DefaultStates;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.JSON,
  DLT.Paths,
  DLT.WorkDir,
  DLT.Engine;

const
  FIXTURES = 'tests\fixtures\v210\schema';
  F_UNIT = 'SchemaTexts.pas';
  F_QUERY = 'Query.sql';
  F_TABLES = 'Tables.sql';
  F_KEYS = 'Keys.sql';
  F_PROCS = 'Procs.sql';
  DB_NAME = 'schema.sqlite';
  MARK = 'FIRE ';
  // positive-control: sql-random-order
  RULE_RANDOM = 'sql-random-order';
  // positive-control: sql-join-without-condition
  RULE_JOIN = 'sql-join-without-condition';
  // positive-control: sql-table-without-primary-key
  RULE_NO_KEY = 'sql-table-without-primary-key';
  // positive-control: sql-date-primary-key
  RULE_DATE_KEY = 'sql-date-primary-key';
  // positive-control: sql-foreign-key-missing
  RULE_NO_FK = 'sql-foreign-key-missing';
  // positive-control: sql-list-in-column
  RULE_LIST = 'sql-list-in-column';
  // positive-control: sql-hidden-exception
  RULE_HIDDEN = 'sql-hidden-exception';
  // positive-control: sql-unused-variable
  RULE_UNUSED = 'sql-unused-variable';
  // positive-control: sql-cursor-not-closed
  RULE_CURSOR = 'sql-cursor-not-closed';

procedure TDLV210SchemaRulesTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v210ruleschema');
  for var LName: string in [F_UNIT, F_QUERY, F_TABLES, F_KEYS, F_PROCS] do
    TFile.Copy(TPath.Combine(TDLPaths.Repo(FIXTURES), LName), TPath.Combine(FDir, LName));
  TFile.WriteAllText(TPath.Combine(FDir, 'empty.json'), '{}', TEncoding.ASCII);
  var R: TDLRunResult:= TDLEngine.Run(['index', FDir, '--db', TPath.Combine(FDir, DB_NAME)], FDir);
  Assert.IsTrue(TFile.Exists(TPath.Combine(FDir, DB_NAME)), 'index: ' + R.StdErr);
end;

procedure TDLV210SchemaRulesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

{ The findings as 'file:line:rule', in the engine's order. }
function TDLV210SchemaRulesTest.Run(const pArgs: array of string): TArray<string>;
begin
  Result:= nil;
  var LArgs: TArray<string>:= nil;
  for var LA: string in pArgs do LArgs:= LArgs + [LA];
  LArgs:= LArgs + ['--json', '--config', TPath.Combine(FDir, 'empty.json')];
  var R: TDLRunResult:= TDLEngine.Run(LArgs, FDir);
  var LRoot: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  try
    Assert.IsNotNull(LRoot, 'no JSON; stderr: ' + R.StdErr);
    var LItems: TJSONArray:= if LRoot is TJSONArray then TJSONArray(LRoot) else LRoot.GetValue<TJSONArray>('findings');
    for var LItem: TJSONValue in LItems do
      Result:= Result + [Format('%s:%d:%s', [ExtractFileName(LItem.GetValue<string>('file_path')),
        LItem.GetValue<Integer>('start_line'), LItem.GetValue<string>('rule')])];
  finally
    LRoot.Free;
  end;
end;

function TDLV210SchemaRulesTest.Marked(const pFile, pRule: string): TArray<string>;
begin
  Result:= nil;
  var LLines: TArray<string>:= TFile.ReadAllLines(TPath.Combine(FDir, pFile));
  for var I: Integer:= 0 to High(LLines) do
    if LLines[I].TrimRight.EndsWith(MARK + pRule) then Result:= Result + [Format('%s:%d:%s', [pFile, I + 1, pRule])];
end;

function TDLV210SchemaRulesTest.OfRule(const pLines: TArray<string>; const pRule: string): TArray<string>;
begin
  Result:= nil;
  for var LLine: string in pLines do
    if LLine.EndsWith(':' + pRule) then Result:= Result + [LLine];
end;

function Sorted(const pLines: TArray<string>): string;
begin
  var LCopy: TArray<string>:= Copy(pLines);
  TArray.Sort<string>(LCopy);
  Result:= string.Join(' ', LCopy);
end;

procedure TDLV210SchemaRulesTest.CheckMarks(const pFile, pRule: string);
begin
  var LWant: TArray<string>:= Marked(pFile, pRule);
  Assert.IsTrue(Length(LWant) > 0, 'the fixture marks a line for ' + pRule);
  Assert.AreEqual(Sorted(LWant), Sorted(OfRule(Run(['lint', TPath.Combine(FDir, pFile), '--enable', pRule]), pRule)));
end;

procedure TDLV210SchemaRulesTest.ScriptMarkedLinesOnly(const pFile, pRule: string);
begin
  CheckMarks(pFile, pRule);
end;

procedure TDLV210SchemaRulesTest.UnitMarkedLinesOnly(const pRule: string);
begin
  CheckMarks(F_UNIT, pRule);
end;

procedure TDLV210SchemaRulesTest.LintAllReadsScriptsTogether;
begin
  var LGot: TArray<string>:= OfRule(Run(['lint-all', '--db', TPath.Combine(FDir, DB_NAME), '--rule', RULE_NO_KEY]), RULE_NO_KEY);
  Assert.AreEqual(Sorted(Marked(F_TABLES, RULE_NO_KEY) + Marked(F_PROCS, RULE_NO_KEY) + Marked(F_UNIT, RULE_NO_KEY)), Sorted(LGot));
end;

procedure TDLV210SchemaRulesTest.KeyScriptGoneReports;
begin
  var LAlone: string:= TPath.Combine(FDir, 'alone');
  TDirectory.CreateDirectory(LAlone);
  TFile.Copy(TPath.Combine(FDir, F_TABLES), TPath.Combine(LAlone, F_TABLES), True);
  var LGot: TArray<string>:= OfRule(Run(['lint', TPath.Combine(LAlone, F_TABLES), '--rule', RULE_NO_KEY]), RULE_NO_KEY);
  Assert.AreEqual(Integer(Length(Marked(F_TABLES, RULE_NO_KEY))) + 2, Integer(Length(LGot)), 'LATERKEY and LATERINDEX have no key now');
end;

procedure TDLV210SchemaRulesTest.RepositoryKeySilences;
const
  KEYED = 'create table KEYED (X integer not null);' + sLineBreak;
  OPEN_TABLE = 'create table OPENTABLE (X integer);' + sLineBreak;
begin
  var LDir: string:= TPath.Combine(FDir, 'repo');
  TDirectory.CreateDirectory(TPath.Combine(LDir, '_D-RAG'));
  TDirectory.CreateDirectory(TPath.Combine(LDir, 'live'));
  TFile.WriteAllText(TPath.Combine(LDir, 'U.pas'), 'unit U; interface implementation end.', TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(LDir, 'P.dpr'), 'program P; uses U in ''U.pas''; begin end.', TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(LDir, 'P.dproj'), '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup>' +
    '<MainSource>P.dpr</MainSource></PropertyGroup><ItemGroup><DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource>' +
    '</DelphiCompile><DCCReference Include="U.pas"/></ItemGroup></Project>', TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(LDir, 'T.sql'), KEYED + OPEN_TABLE, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(LDir, 'live\db.ddl'), KEYED + OPEN_TABLE + 'alter table KEYED add constraint PK_KEYED primary key (X);', TEncoding.ASCII);
  var LDb: string:= TPath.Combine(LDir, 'p.sqlite');
  var LProject: string:= TPath.Combine(LDir, 'P.dproj');
  TDLEngine.Run(['index', '--project', LProject, '--db', LDb], LDir);
  Assert.AreEqual('T.sql:1:' + RULE_NO_KEY + ' T.sql:2:' + RULE_NO_KEY, Sorted(Run(['lint-all', '--db', LDb, '--rule', RULE_NO_KEY])), 'no repository yet');
  var LRepo: string:= TPath.Combine(LDir, 'P.dlrepo');
  TDLEngine.Run(['repo', 'init', '--repo', LRepo], LDir);
  TDLEngine.Run(['repo', 'seed-fb', '--ddl', TPath.Combine(LDir, 'live\db.ddl'), '--repo', LRepo, '--apply'], LDir);
  TFile.WriteAllText(TPath.Combine(LDir, '_D-RAG\drag-lint-project.json'), '{"fieldRepository": "P.dlrepo"}', TEncoding.ASCII);
  Assert.AreEqual('T.sql:2:' + RULE_NO_KEY, Sorted(Run(['lint-all', '--db', LDb, '--rule', RULE_NO_KEY])), 'the repository knows the key of KEYED');
end;

procedure TDLV210SchemaRulesTest.DefaultStates;
begin
  var LGot: TArray<string>:= Run(['lint', TPath.Combine(FDir, F_QUERY)]) + Run(['lint', TPath.Combine(FDir, F_TABLES)])
    + Run(['lint', TPath.Combine(FDir, F_PROCS)]);
  for var LRule: string in [RULE_JOIN, RULE_NO_KEY, RULE_HIDDEN, RULE_UNUSED] do
    Assert.IsTrue(Length(OfRule(LGot, LRule)) > 0, LRule + ' is ON');
  for var LRule: string in [RULE_RANDOM, RULE_LIST, RULE_DATE_KEY, RULE_NO_FK, RULE_CURSOR] do
    Assert.AreEqual('', Sorted(OfRule(LGot, LRule)), LRule + ' is OFF');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210SchemaRulesTest);

end.
