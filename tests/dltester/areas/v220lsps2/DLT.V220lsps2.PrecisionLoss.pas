unit DLT.V220lsps2.PrecisionLoss;

/// <summary>2.2 slice S2 of the typed-rules design: schema-precision-loss on tests\fixtures\v220\lsps2 (a field repository
/// seeded from db.ddl with BIGINT, INT128, NUMERIC, DECFLOAT(16) and DECFLOAT(34) columns), the --repo switch of lint /
/// lint-all, the stderr line for a repository older than this engine, and the FireDAC behaviour the rule's messages state.</summary>
/// <remarks>A fixture line that must report ends with "FIRE schema-precision-loss"; the findings of a run must be exactly those
/// lines, so every other accessor of the fixture is a negative case (a widening read, a write, a memory table that states no
/// table, a column the repository does not know). The engine runs in-process. Category v220lsps2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The rule, its switches and its messages against the marked fixture.</summary>
  [TestFixture]
  [Category('v220lsps2')]
  TDLV220PrecisionLossTest = class
  strict private
    FDir: string;
    FDb: string;
    FRepo: string;
    function Run(const pArgs: array of string): TArray<string>;
    function Marked: TArray<string>;
    function OldRepo: string;
  public
    /// <summary>Copies the fixture, seeds its repository from db.ddl and indexes the project.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>lint-all --rule reports exactly the marked lines.</summary>
    [Test] procedure LintAllMarkedLinesOnly;
    /// <summary>lint &lt;file&gt; --rule reports the same lines.</summary>
    [Test] procedure LintFileMarkedLinesOnly;
    /// <summary>The rule is OFF by default; --enable turns it on (positive control).</summary>
    [Test] procedure OffByDefault;
    /// <summary>A message names table, column, exact type, accessor and what the accessor does.</summary>
    [Test] procedure MessagesNameTypeAndEffect;
    /// <summary>A project without a configured repository is silent; --repo names one and the rule reports.</summary>
    [Test] procedure RepoSwitch;
    /// <summary>A repository older than this engine still serves facts and is named once on stderr with the fix.</summary>
    [Test] procedure OldRepositoryLine;
    /// <summary>The FireDAC / Data.DB behaviour the messages state (pinned, not assumed).</summary>
    [Test] procedure FireDacBehaviour;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.JSON,
  System.RegularExpressions,
  Data.DB,
  Data.FmtBcd,
  FireDAC.Comp.Client,
  FireDAC.Stan.Intf,
  FireDAC.Comp.DataSet,
  DLT.Paths,
  DLT.WorkDir,
  DLT.Process,
  DLT.Engine;

const
  FIXTURES = 'tests\fixtures\v220\lsps2';
  F_UNIT = 'Precision.pas';
  F_FILES: array[0..3] of string = ('Precision.pas', 'P.dpr', 'P.dproj', 'db.ddl');
  DB_NAME = 'p.sqlite';
  REPO_NAME = 'P.dlrepo';
  MARK = 'FIRE ';
  // positive-control: schema-precision-loss
  RULE = 'schema-precision-loss';
  MIGRATE_HINT = 'run repo migrate --apply';
  BIG_VALUE = 3_000_000_005;
  BIG_LOW32 = -1294967291;
  SMALL_FRACTION = '12.75';
  ROUNDED = 13;
  WIDE_DECIMAL = '1234567890123456789012345678.1234';
  NUMERIC_PRECISION = 18;
  DECFLOAT_PRECISION = 34;
  SCALE4 = 4;
  MIN_MARKS = 10;

procedure TDLV220PrecisionLossTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v220lsps2');
  for var LName: string in F_FILES do
    TFile.Copy(TPath.Combine(TDLPaths.Repo(FIXTURES), LName), TPath.Combine(FDir, LName));
  TDirectory.CreateDirectory(TPath.Combine(FDir, '_D-RAG'));
  TFile.WriteAllText(TPath.Combine(FDir, 'empty.json'), '{}', TEncoding.ASCII);
  FRepo:= TPath.Combine(FDir, REPO_NAME);
  var R: TDLRunResult:= TDLEngine.Run(['repo', 'init', '--repo', FRepo], FDir);
  Assert.AreEqual(0, R.ExitCode, 'repo init: ' + R.StdOut + R.StdErr);
  R:= TDLEngine.Run(['repo', 'seed-fb', '--ddl', TPath.Combine(FDir, 'db.ddl'), '--repo', FRepo, '--apply'], FDir);
  Assert.AreEqual(0, R.ExitCode, 'repo seed-fb: ' + R.StdOut + R.StdErr);
  TFile.WriteAllText(TPath.Combine(FDir, '_D-RAG\drag-lint-project.json'), '{"fieldRepository": "' + REPO_NAME + '"}',
    TEncoding.ASCII);
  FDb:= TPath.Combine(FDir, '_D-RAG\P.sqlite');
  R:= TDLEngine.Run(['index', '--project', TPath.Combine(FDir, 'P.dproj'), '--db', FDb], FDir);
  Assert.IsTrue(TFile.Exists(FDb), 'index: ' + R.StdErr);
end;

procedure TDLV220PrecisionLossTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

{ The findings as 'file:line:rule'. }
function TDLV220PrecisionLossTest.Run(const pArgs: array of string): TArray<string>;
begin
  Result:= nil;
  var LArgs: TArray<string>:= nil;
  for var LA: string in pArgs do LArgs:= LArgs + [LA];
  LArgs:= LArgs + ['--json', '--config', TPath.Combine(FDir, 'empty.json')];
  var R: TDLRunResult:= TDLEngine.Run(LArgs, FDir);
  var LRoot: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  try
    Assert.IsNotNull(LRoot, 'no JSON (exit ' + R.ExitCode.ToString + '); stderr: ' + R.StdErr);
    var LItems: TJSONArray:= if LRoot is TJSONArray then TJSONArray(LRoot) else LRoot.GetValue<TJSONArray>('findings');
    for var LItem: TJSONValue in LItems do
      Result:= Result + [Format('%s:%d:%s', [ExtractFileName(LItem.GetValue<string>('file_path')),
        LItem.GetValue<Integer>('start_line'), LItem.GetValue<string>('rule')])];
  finally
    LRoot.Free;
  end;
end;

function TDLV220PrecisionLossTest.Marked: TArray<string>;
begin
  Result:= nil;
  var LLines: TArray<string>:= TFile.ReadAllLines(TPath.Combine(FDir, F_UNIT));
  for var I: Integer:= 0 to High(LLines) do
    if LLines[I].TrimRight.EndsWith(MARK + RULE) then Result:= Result + [Format('%s:%d:%s', [F_UNIT, I + 1, RULE])];
end;

{ The lines of the rule. }
function OfRule(const pLines: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var LLine: string in pLines do
    if LLine.EndsWith(':' + RULE) then Result:= Result + [LLine];
end;

function Sorted(const pLines: TArray<string>): string;
begin
  var LCopy: TArray<string>:= Copy(pLines);
  TArray.Sort<string>(LCopy);
  Result:= string.Join(' ', LCopy);
end;

{ A schema-8 copy of the fixture repository: its SQL backup with the tables of the later schemas and the version taken out, restored. }
function TDLV220PrecisionLossTest.OldRepo: string;
begin
  Result:= TPath.Combine(FDir, 'old.dlrepo');
  if TFile.Exists(Result) then Exit;
  var LSql: string:= TPath.Combine(FDir, 'old.sql');
  var R: TDLRunResult:= TDLEngine.Run(['repo', 'backup', '--repo', FRepo, '--format', 'sql', '--output', LSql], FDir);
  Assert.AreEqual(0, R.ExitCode, 'repo backup: ' + R.StdOut + R.StdErr);
  var T: string:= TFile.ReadAllText(LSql);
  T:= TRegEx.Replace(T, '^-- DLREPO-SQL \d+', '-- DLREPO-SQL 8', [roMultiLine]);
  for var LTable: string in ['DL_DATASET_HOMES', 'DL_FIELD_PROVENANCE', 'DL_GRID_VIEW_EVENTS', 'DL_DATASET_ORIGINS',
    'DL_EVENT_SIDES', 'DL_DATASET_EVENTS'] do
  begin
    T:= TRegEx.Replace(T, '^CREATE TABLE "' + LTable + '"[^\n]*\n', '', [roMultiLine]);
    T:= TRegEx.Replace(T, '^-- end ' + LTable + ' 0\r?\n', '', [roMultiLine]);
  end;
  T:= T.Replace('"DESTTABLE" VARCHAR(68) CHECK (length("DESTTABLE") <= 68)', '"DESTTABLE" VARCHAR(35) CHECK (length("DESTTABLE") <= 35)');
  { schema 15: two columns more, empty here }
  T:= TRegEx.Replace(T, ', "(LONG_LABEL|SENSITIVE)" VARCHAR\(\d+\) CHECK \(length\("\1"\) <= \d+\)', '');
  T:= TRegEx.Replace(T, '^(INSERT INTO "DL_FIELDS_INFO" \([^\n]*), "LONG_LABEL", "SENSITIVE"\) VALUES \(([^\n]*), NULL, NULL\);', '$1) VALUES ($2);', [roMultiLine]);
  T:= TRegEx.Replace(T, 'VALUES \(''schema_version'', ''\d+''\)', 'VALUES (''schema_version'', ''8'')');
  TFile.WriteAllText(LSql, T, TEncoding.ASCII);
  R:= TDLEngine.Run(['repo', 'restore', '--repo', Result, '--in', LSql, '--format', 'sql'], FDir);
  Assert.AreEqual(0, R.ExitCode, 'repo restore: ' + R.StdOut + R.StdErr);
  R:= TDLEngine.Run(['repo', 'info', '--repo', Result], FDir);
  Assert.IsTrue(R.StdOut.Contains('schema_version: 8'), 'the copy is schema 8: ' + R.StdOut);
end;

procedure TDLV220PrecisionLossTest.LintAllMarkedLinesOnly;
begin
  var LWant: TArray<string>:= Marked;
  Assert.IsTrue(Length(LWant) > MIN_MARKS, 'the fixture marks lines');
  Assert.AreEqual(Sorted(LWant), Sorted(OfRule(Run(['lint-all', '--db', FDb, '--rule', RULE]))));
end;

procedure TDLV220PrecisionLossTest.LintFileMarkedLinesOnly;
begin
  Assert.AreEqual(Sorted(Marked), Sorted(OfRule(Run(['lint', TPath.Combine(FDir, F_UNIT), '--db', FDb, '--rule', RULE]))));
end;

procedure TDLV220PrecisionLossTest.OffByDefault;
begin
  Assert.AreEqual('', Sorted(OfRule(Run(['lint-all', '--db', FDb]))), 'OFF by default');
  Assert.AreEqual(Sorted(Marked), Sorted(OfRule(Run(['lint-all', '--db', FDb, '--enable', RULE]))), '--enable turns it on');
end;

procedure TDLV220PrecisionLossTest.MessagesNameTypeAndEffect;
begin
  TDLEngine.Run(['lint-all', '--db', FDb, '--rule', RULE, '--config', TPath.Combine(FDir, 'empty.json'),
    '--output', TPath.Combine(FDir, 'report.txt')], FDir);
  var T: string:= TFile.ReadAllText(TPath.Combine(FDir, 'report.txt'));
  Assert.IsTrue(T.Contains('AMOUNTS.ID is BIGINT: AsInteger keeps the low 32 bits'), T);
  Assert.IsTrue(T.Contains('AMOUNTS.PRICE is NUMERIC(18,4): AsInteger rounds the fraction away'), T);
  Assert.IsTrue(T.Contains('AMOUNTS.PRICE is NUMERIC(18,4): AsFloat keeps 15 significant digits'), T);
  Assert.IsTrue(T.Contains('AMOUNTS.WIDE is NUMERIC(15,6): AsCurrency keeps 4 decimals'), T);
  Assert.IsTrue(T.Contains('AMOUNTS.BIG is INT128: AsLargeInt'), T);
  Assert.IsTrue(T.Contains('AMOUNTS.D34 is DECFLOAT(34): AsFloat keeps 15 significant digits'), T);
  Assert.IsTrue(T.Contains('AMOUNTS.D16 is DECFLOAT(16): AsInteger'), T);
  Assert.IsTrue(T.Contains('AMOUNTS.QTY is INTEGER: AsSingle keeps 7 significant digits'), T);
end;

procedure TDLV220PrecisionLossTest.RepoSwitch;
begin
  var LDir: string:= TPath.Combine(FDir, 'norepo');
  TDirectory.CreateDirectory(TPath.Combine(LDir, '_D-RAG'));
  for var LName: string in F_FILES do
    TFile.Copy(TPath.Combine(FDir, LName), TPath.Combine(LDir, LName), True);
  var LDb: string:= TPath.Combine(LDir, '_D-RAG\P.sqlite');
  TDLEngine.Run(['index', '--project', TPath.Combine(LDir, 'P.dproj'), '--db', LDb], LDir);
  Assert.AreEqual('', Sorted(OfRule(Run(['lint-all', '--db', LDb, '--rule', RULE]))), 'no repository configured: silent');
  Assert.AreEqual(Sorted(Marked), Sorted(OfRule(Run(['lint-all', '--db', LDb, '--rule', RULE, '--repo', FRepo]))), 'lint-all --repo');
  Assert.AreEqual(Sorted(Marked), Sorted(OfRule(Run(['lint', TPath.Combine(LDir, F_UNIT), '--db', LDb, '--rule', RULE,
    '--repo', FRepo]))), 'lint --repo');
end;

procedure TDLV220PrecisionLossTest.OldRepositoryLine;
begin
  var LArgs: TArray<string>:= ['lint-all', '--db', FDb, '--rule', RULE, '--config', TPath.Combine(FDir, 'empty.json'),
    '--output', TPath.Combine(FDir, 'old.txt')];
  { spawned: the stderr notes speak once per PROCESS, and the in-process host ran lint before }
  var LNew: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, LArgs, FDir);
  Assert.IsTrue(LNew.StdErr.Contains('schema facts '), 'the banner (positive control): ' + LNew.StdErr);
  Assert.IsFalse(LNew.StdErr.Contains(MIGRATE_HINT), 'a current repository: no hint; ' + LNew.StdErr);
  var LOld: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, LArgs + ['--repo', OldRepo], FDir);
  var LHits: Integer:= TRegEx.Matches(LOld.StdErr, TRegEx.Escape(MIGRATE_HINT)).Count;
  Assert.AreEqual(1, LHits, 'named once: ' + LOld.StdErr);
  Assert.IsTrue(LOld.StdErr.Contains('old.dlrepo is schema 8'), LOld.StdErr);
  Assert.AreEqual(Sorted(Marked), Sorted(OfRule(Run(['lint-all', '--db', FDb, '--rule', RULE, '--repo', OldRepo]))),
    'an old repository still serves its facts');
end;

procedure TDLV220PrecisionLossTest.FireDacBehaviour;
begin
  var M: TFDMemTable:= TFDMemTable.Create(nil);
  try
    M.FieldDefs.Add('L', ftLargeint);
    M.FieldDefs.Add('B', ftBCD, SCALE4);
    M.FieldDefs[1].Precision:= NUMERIC_PRECISION;
    M.FieldDefs.Add('F', ftFMTBcd, SCALE4);
    M.FieldDefs[2].Precision:= DECFLOAT_PRECISION;
    M.CreateDataSet;
    M.Append;
    M.FieldByName('L').AsLargeInt:= BIG_VALUE;
    M.FieldByName('B').AsBCD:= StrToBcd(SMALL_FRACTION, TFormatSettings.Invariant);
    M.FieldByName('F').AsBCD:= StrToBcd(WIDE_DECIMAL, TFormatSettings.Invariant);
    M.Post;
    Assert.AreEqual('TLargeintField', M.FieldByName('L').ClassName);
    Assert.AreEqual(BIG_LOW32, M.FieldByName('L').AsInteger, 'TLargeintField.AsInteger keeps the low 32 bits, no exception');
    Assert.AreEqual(ROUNDED, M.FieldByName('B').AsInteger, 'TBCDField.AsInteger rounds the fraction away');
    Assert.AreEqual(Int64(ROUNDED), M.FieldByName('B').AsLargeInt, 'TBCDField.AsLargeInt rounds the fraction away');
    Assert.AreEqual(WIDE_DECIMAL, M.FieldByName('F').AsString, 'TFMTBCDField keeps 34 digits as text');
    Assert.AreNotEqual(WIDE_DECIMAL, FloatToStr(M.FieldByName('F').AsFloat, TFormatSettings.Invariant), 'AsFloat of 34 digits loses digits');
    Assert.AreEqual(0, M.FieldByName('F').AsInteger, 'TFMTBCDField.AsInteger of a 28-digit value reads 0, no exception');
    Assert.AreEqual(Low(Int64), M.FieldByName('F').AsLargeInt, 'TFMTBCDField.AsLargeInt past Int64 reads Low(Int64), no exception');
  finally
    M.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220PrecisionLossTest);

end.
