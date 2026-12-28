unit DLT.V311chart.ClosedPipe;

/// <summary>A reader that stops early, `drag-lint schema | select -First 5`: exit code 3 (owner ruling 2026-10-30), one plain sentence, no FATAL.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.V311chart.Fixture;

type
  [TestFixture]
  [Category('v311chart')]
  TDLV311chartClosedPipeTest = class
  strict private
    FFx: TTripFx;
  public
    [SetupFixture] procedure SetupFixture;
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The verbs that print much; ask, doc-coverage and lint-all turn every other exception into an error of their own.</summary>
    /// <param name="pCommand">The arguments, separated by ;. DB stands for the index, UNIT for a source file, SQL for a query with 9000 rows.</param>
    [Test]
    [TestCase('Schema', 'schema;--db;DB')]
    [TestCase('SchemaJson', 'schema;--json;--db;DB')]
    [TestCase('Help', '--help')]
    [TestCase('Rules', 'rules')]
    [TestCase('RulesJson', 'rules;--json')]
    [TestCase('Info', 'info;--db;DB')]
    [TestCase('Outline', 'outline;--in;UNIT;--db;DB')]
    [TestCase('Query', 'query;--name;Create;--db;DB')]
    [TestCase('QueryJson', 'query;--name;Create;--json;--db;DB')]
    [TestCase('LongSql', 'sql;--query;SQL;--limit;9000;--db;DB')]
    [TestCase('LongSqlJson', 'sql;--query;SQL;--limit;9000;--json;--db;DB')]
    [TestCase('CallTree', 'reverse-calltree;--qname;ReadValue;--db;DB')]
    [TestCase('CallGraph', 'callgraph;--qname;TStockStore.HandleTableLoad;--db;DB')]
    [TestCase('Butterfly', 'butterfly;--qname;TStockStore.HandleTableLoad;--db;DB')]
    [TestCase('Lint', 'lint;UNIT;--enable;magic-literal,missing-doc-comment;--db;DB')]
    [TestCase('LintAll', 'lint-all;--enable;magic-literal,missing-doc-comment;--db;DB')]
    [TestCase('DocCoverage', 'doc-coverage;--db;DB')]
    [TestCase('Metrics', 'metrics;--db;DB')]
    [TestCase('Report', 'report;--db;DB')]
    [TestCase('Cycles', 'cycles;--json;--db;DB')]
    [TestCase('Graph', 'graph;--format;dot;--db;DB')]
    [TestCase('Ask', 'ask;what-it-calls;--target;TStockStore.HandleTableLoad;--plain;--out-root;OUT;--db;DB')]
    procedure TheRunEndsWithOneSentence(const pCommand: string);
    /// <summary>Another failed write to stdout is an error of its own and says so.</summary>
    [Test] procedure AnotherFailedWriteStaysFatal;
  end;

implementation

uses
  System.SysUtils,
  Winapi.Windows,
  DLT.Paths,
  DLT.T4as1.ClosedPipeKeepsExit3;

const
  EXIT_CUT_OFF = 3;
  LONG_SQL = 'WITH RECURSIVE n(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM n WHERE i < 9000) SELECT i, printf(''%060d'', i) FROM n';

procedure TDLV311chartClosedPipeTest.SetupFixture;
begin
  FFx:= TTripFx.Bare('v311pipe');
  FFx.IndexBranch;
end;

procedure TDLV311chartClosedPipeTest.TearDownFixture;
begin
  FFx.Drop;
end;

procedure TDLV311chartClosedPipeTest.TheRunEndsWithOneSentence(const pCommand: string);
begin
  var Args: TArray<string>:= pCommand.Split([';']);
  for var K: Integer:= 0 to High(Args) do
    if Args[K] = 'DB' then
      Args[K]:= FFx.At('bserver.sqlite')
    else if Args[K] = 'UNIT' then
      Args[K]:= FFx.At('branch\server\uStockStore.pas')
    else if Args[K] = 'SQL' then
      Args[K]:= LONG_SQL
    else if Args[K] = 'OUT' then
      Args[K]:= FFx.At('out');
  { closed before the first byte: a short answer would fit into the pipe }
  var R: TReader:= RunReader(TDLPaths.EngineExe, Args, 0);
  Assert.AreEqual(EXIT_CUT_OFF, R.Code, R.Err);
  Assert.Contains(R.Err, 'drag-lint: the reader closed the output early; the rest of the answer was not written (exit code 3)');
  Assert.DoesNotContain(R.Err, 'FATAL');
  Assert.DoesNotContain(R.Err, 'I/O error');
end;

procedure TDLV311chartClosedPipeTest.AnotherFailedWriteStaysFatal;
begin
  var Security: TSecurityAttributes:= Default(TSecurityAttributes);
  Security.nLength:= SizeOf(Security);
  Security.bInheritHandle:= True;
  { a file that is open for reading only takes no output }
  var Handle: THandle:= CreateFile(PChar(FFx.At('branch\server\uStockStore.pas')), GENERIC_READ, FILE_SHARE_READ, @Security, OPEN_EXISTING, 0, 0);
  Assert.AreNotEqual(INVALID_HANDLE_VALUE, Handle);
  try
    var R: TReader:= RunReader(TDLPaths.EngineExe, ['rules'], 0, Handle);
    Assert.AreEqual(EXIT_CUT_OFF, R.Code, R.Err);
    Assert.Contains(R.Err, 'FATAL: EInOutError: File access denied');
    Assert.DoesNotContain(R.Err, 'the reader closed');
  finally
    CloseHandle(Handle);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV311chartClosedPipeTest);

end.
