unit DLT.V200rulesql.SqlRules;

/// <summary>The SQL text rules of 2.0 on tests\fixtures\v200\sql: sql-null-comparison, sql-insert-without-columns,
/// sql-joined-without-space and sql-like-leading-wildcard, in Pascal strings, in form properties and in a .sql file.</summary>
/// <remarks>A fixture line that must report carries "FIRE rule"; the findings of a run must be exactly those lines, so every
/// other line of the fixture is a negative case (UPDATE .. SET X = NULL, IS NOT DISTINCT FROM NULL, PSQL assignments, NULL in a
/// quoted text or a comment, a table name the program computes, prose). Form files cannot hold a mark: their lines are named here.
/// The engine is spawned. Category v200rulesql.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The four SQL text rules against the marked fixtures.</summary>
  [TestFixture]
  [Category('v200rulesql')]
  TDLV200SqlRulesTest = class
  strict private
    FDir: string;
    function Run(const pArgs: array of string): TArray<string>;
    function Marked(const pFile, pRule: string): TArray<string>;
    function OfRule(const pLines: TArray<string>; const pRule: string): TArray<string>;
    procedure CheckMarks(const pFile, pRule: string; const pExtra: TArray<string>);
  public
    /// <summary>Copies the fixtures to a scratch folder and indexes them.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>In a unit each rule reports exactly its marked lines.</summary>
    /// <param name="pRule">The rule.</param>
    [Test]
    [TestCase('Null', 'sql-null-comparison')]
    [TestCase('Insert', 'sql-insert-without-columns')]
    [TestCase('Joined', 'sql-joined-without-space')]
    [TestCase('Like', 'sql-like-leading-wildcard')]
    procedure UnitMarkedLinesOnly(const pRule: string);
    /// <summary>In a .sql file each rule reports exactly its marked lines; a repeated INSERT counts once per table.</summary>
    /// <param name="pRule">The rule.</param>
    [Test]
    [TestCase('Null', 'sql-null-comparison')]
    [TestCase('Insert', 'sql-insert-without-columns')]
    [TestCase('Like', 'sql-like-leading-wildcard')]
    procedure SqlFileMarkedLinesOnly(const pRule: string);
    /// <summary>The bad query and the bad InsertSQL of the form are reported in the .dfm; the good ones are silent.</summary>
    [Test] procedure FormLines;
    /// <summary>lint-all reports the .sql file that stands beside the sources.</summary>
    [Test] procedure LintAllReadsSqlFiles;
    /// <summary>A plain lint runs the three rules that are ON and not the LIKE rule.</summary>
    [Test] procedure DefaultStates;
    /// <summary>The column of a finding is the column of the operator inside the string.</summary>
    [Test] procedure ColumnPointsIntoTheString;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.Generics.Collections,
  System.JSON,
  DLT.Paths,
  DLT.WorkDir,
  DLT.Engine;

const
  FIXTURES = 'tests\fixtures\v200\sql';
  F_UNIT = 'SqlTexts.pas';
  F_FORM = 'SqlForm.pas';
  F_DFM = 'SqlForm.dfm';
  F_SQL = 'Script.sql';
  DB_NAME = 'sql.sqlite';
  MARK = 'FIRE ';
  // positive-control: sql-null-comparison
  RULE_NULL = 'sql-null-comparison';
  // positive-control: sql-insert-without-columns
  RULE_INSERT = 'sql-insert-without-columns';
  // positive-control: sql-joined-without-space
  RULE_JOINED = 'sql-joined-without-space';
  // positive-control: sql-like-leading-wildcard
  RULE_LIKE = 'sql-like-leading-wildcard';

procedure TDLV200SqlRulesTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v200rulesql');
  for var LName: string in [F_UNIT, F_FORM, F_DFM, F_SQL] do
    TFile.Copy(TPath.Combine(TDLPaths.Repo(FIXTURES), LName), TPath.Combine(FDir, LName));
  TFile.WriteAllText(TPath.Combine(FDir, 'empty.json'), '{}', TEncoding.ASCII);
  var R: TDLRunResult:= TDLEngine.Run(['index', FDir, '--db', TPath.Combine(FDir, DB_NAME)], FDir);
  Assert.IsTrue(TFile.Exists(TPath.Combine(FDir, DB_NAME)), 'index: ' + R.StdErr);
end;

procedure TDLV200SqlRulesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

{ The findings as 'file:line:rule', in the engine's order. }
function TDLV200SqlRulesTest.Run(const pArgs: array of string): TArray<string>;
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

function TDLV200SqlRulesTest.Marked(const pFile, pRule: string): TArray<string>;
begin
  Result:= nil;
  var LLines: TArray<string>:= TFile.ReadAllLines(TPath.Combine(FDir, pFile));
  for var I: Integer:= 0 to High(LLines) do
    if LLines[I].TrimRight.EndsWith(MARK + pRule) then Result:= Result + [Format('%s:%d:%s', [pFile, I + 1, pRule])];
end;

function TDLV200SqlRulesTest.OfRule(const pLines: TArray<string>; const pRule: string): TArray<string>;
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

procedure TDLV200SqlRulesTest.CheckMarks(const pFile, pRule: string; const pExtra: TArray<string>);
begin
  var LWant: TArray<string>:= Marked(pFile, pRule);
  Assert.IsTrue(Length(LWant) > 0, 'the fixture marks a line for ' + pRule);
  Assert.AreEqual(Sorted(LWant + pExtra), Sorted(OfRule(Run(['lint', TPath.Combine(FDir, pFile), '--enable', pRule]), pRule)));
end;

procedure TDLV200SqlRulesTest.UnitMarkedLinesOnly(const pRule: string);
begin
  { the line inside the multi-line literal cannot carry a mark }
  var LExtra: TArray<string>:= nil;
  if pRule = RULE_NULL then
  begin
    var LLines: TArray<string>:= TFile.ReadAllLines(TPath.Combine(FDir, F_UNIT));
    for var I: Integer:= 0 to High(LLines) do
      if LLines[I].Trim = 'where B = null' then LExtra:= LExtra + [Format('%s:%d:%s', [F_UNIT, I + 1, pRule])];
    Assert.AreEqual(1, Integer(Length(LExtra)), 'the multi-line literal is in the fixture');
  end;
  CheckMarks(F_UNIT, pRule, LExtra);
end;

procedure TDLV200SqlRulesTest.SqlFileMarkedLinesOnly(const pRule: string);
begin
  CheckMarks(F_SQL, pRule, nil);
end;

procedure TDLV200SqlRulesTest.FormLines;
begin
  var LGot: TArray<string>:= Run(['lint', TPath.Combine(FDir, F_FORM), '--enable', RULE_LIKE]);
  Assert.AreEqual(F_DFM + ':7:' + RULE_NULL, Sorted(OfRule(LGot, RULE_NULL)));
  Assert.AreEqual(F_DFM + ':22:' + RULE_INSERT, Sorted(OfRule(LGot, RULE_INSERT)));
  Assert.AreEqual(F_DFM + ':8:' + RULE_LIKE, Sorted(OfRule(LGot, RULE_LIKE)));
  Assert.AreEqual('', Sorted(OfRule(LGot, RULE_JOINED)), 'the lines of a form list are not joined');
end;

procedure TDLV200SqlRulesTest.LintAllReadsSqlFiles;
begin
  var LGot: TArray<string>:= OfRule(Run(['lint-all', '--db', TPath.Combine(FDir, DB_NAME), '--rule', RULE_NULL]), RULE_NULL);
  var LSql: TArray<string>:= nil;
  for var LLine: string in LGot do
    if LLine.StartsWith(F_SQL) then LSql:= LSql + [LLine];
  Assert.AreEqual(Sorted(Marked(F_SQL, RULE_NULL)), Sorted(LSql));
  Assert.IsTrue(Length(LGot) > Length(LSql), 'the unit and the form are in the run too');
end;

procedure TDLV200SqlRulesTest.DefaultStates;
begin
  var LGot: TArray<string>:= Run(['lint', TPath.Combine(FDir, F_UNIT)]);
  for var LRule: string in [RULE_NULL, RULE_INSERT, RULE_JOINED] do
    Assert.IsTrue(Length(OfRule(LGot, LRule)) > 0, LRule + ' is ON');
  Assert.AreEqual('', Sorted(OfRule(LGot, RULE_LIKE)), RULE_LIKE + ' is OFF');
end;

procedure TDLV200SqlRulesTest.ColumnPointsIntoTheString;
begin
  var LFile: string:= TPath.Combine(FDir, F_UNIT);
  var LLines: TArray<string>:= TFile.ReadAllLines(LFile);
  var R: TDLRunResult:= TDLEngine.Run(['lint', LFile, '--rule', RULE_NULL, '--json', '--config', TPath.Combine(FDir, 'empty.json')], FDir);
  var LRoot: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  try
    Assert.IsTrue(LRoot is TJSONArray, 'no JSON array; stderr: ' + R.StdErr);
    var LChecked: Integer:= 0;
    for var LItem: TJSONValue in TJSONArray(LRoot) do
    begin
      var LLine: string:= LLines[LItem.GetValue<Integer>('start_line') - 1];
      if not LLine.Contains('B <> NULL') then Continue;
      Assert.AreEqual(Pos('<>', LLine), LItem.GetValue<Integer>('start_col'));
      Inc(LChecked);
    end;
    Assert.AreEqual(1, LChecked, 'the <> finding is in the run');
  finally
    LRoot.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV200SqlRulesTest);

end.
