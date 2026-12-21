unit DLT.V220lspsorig.MemberOrigin;

/// <summary>2.2 LSPSORIG: the origin of a pipe-fed memory table. `repo read-origins` traces every member memory table of a
/// project index (DRagLint.FieldRepo.CacheOriginTrace) and records its fills as DL_DATASET_ORIGINS rows under the home
/// `@Class.Field`; schema-precision-loss then reads a FieldByName of such a table as a column of the ONE table every fill
/// names. Fixture tests\fixtures\v220\lspsorig.</summary>
/// <remarks>A fixture line that must report ends with "FIRE schema-precision-loss". Without origin rows the rule is silent
/// (the memory table states no table); with them it reports exactly the marked lines; a table filled from no named table or
/// from two tables stays silent. The engine runs in-process. Category v220lspsorig.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>repo read-origins and the schema rules on its rows, against the marked fixture.</summary>
  [TestFixture]
  [Category('v220lspsorig')]
  TDLV220MemberOriginTest = class
  strict private
    FDir: string;
    FDb: string;
    FRepo: string;
    FLinked: string;
    function Run(const pArgs: array of string): TArray<string>;
    function Marked: TArray<string>;
  public
    /// <summary>Copies the fixture, seeds two repositories from db.ddl, indexes the project and runs read-origins --apply on
    /// the second.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Without origin rows the memory table states no table: silent (negative control).</summary>
    [Test] procedure NoOriginRowSilent;
    /// <summary>With the rows, lint-all reports exactly the marked lines (positive control).</summary>
    [Test] procedure OriginRowFires;
    /// <summary>lint &lt;file&gt; reports the same lines.</summary>
    [Test] procedure LintFileFires;
    /// <summary>The report names each member home and the one table it is linked to, or `-`.</summary>
    [Test] procedure ReportLinksOneTable;
    /// <summary>Without --apply nothing is written; a second run after --apply has no change.</summary>
    [Test] procedure DryRunWritesNothing;
    /// <summary>The rows are in the repository: the SQL backup holds the linked fill with its table and routine.</summary>
    [Test] procedure RowsInRepository;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.JSON,
  System.Hash,
  DLT.Paths,
  DLT.WorkDir,
  DLT.Engine;

const
  FIXTURES = 'tests\fixtures\v220\lspsorig';
  F_UNIT = 'Origins.pas';
  F_FILES: array[0..3] of string = ('Origins.pas', 'P.dpr', 'P.dproj', 'db.ddl');
  MARK = 'FIRE ';
  // positive-control: schema-precision-loss
  RULE = 'schema-precision-loss';
  SUB = 'read-origins';
  MIN_MARKS = 2;

procedure TDLV220MemberOriginTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v220lspsorig');
  for var LName: string in F_FILES do
    TFile.Copy(TPath.Combine(TDLPaths.Repo(FIXTURES), LName), TPath.Combine(FDir, LName));
  TDirectory.CreateDirectory(TPath.Combine(FDir, '_D-RAG'));
  TFile.WriteAllText(TPath.Combine(FDir, 'empty.json'), '{}', TEncoding.ASCII);
  FRepo:= TPath.Combine(FDir, 'P.dlrepo');
  FLinked:= TPath.Combine(FDir, 'linked.dlrepo');
  for var LRepo: string in [FRepo, FLinked] do
  begin
    var R: TDLRunResult:= TDLEngine.Run(['repo', 'init', '--repo', LRepo], FDir);
    Assert.AreEqual(0, R.ExitCode, 'repo init: ' + R.StdOut + R.StdErr);
    R:= TDLEngine.Run(['repo', 'seed-fb', '--ddl', TPath.Combine(FDir, 'db.ddl'), '--repo', LRepo, '--apply'], FDir);
    Assert.AreEqual(0, R.ExitCode, 'repo seed-fb: ' + R.StdOut + R.StdErr);
  end;
  FDb:= TPath.Combine(FDir, '_D-RAG\P.sqlite');
  var R: TDLRunResult:= TDLEngine.Run(['index', '--project', TPath.Combine(FDir, 'P.dproj'), '--db', FDb], FDir);
  Assert.IsTrue(TFile.Exists(FDb), 'index: ' + R.StdErr);
  R:= TDLEngine.Run(['repo', SUB, '--repo', FLinked, '--db', FDb, '--apply'], FDir);
  Assert.AreEqual(0, R.ExitCode, 'repo read-origins --apply: ' + R.StdOut + R.StdErr);
end;

procedure TDLV220MemberOriginTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

{ The findings of the rule as 'file:line:rule'. }
function TDLV220MemberOriginTest.Run(const pArgs: array of string): TArray<string>;
begin
  Result:= nil;
  var LArgs: TArray<string>:= nil;
  for var LA: string in pArgs do LArgs:= LArgs + [LA];
  LArgs:= LArgs + ['--rule', RULE, '--json', '--config', TPath.Combine(FDir, 'empty.json')];
  var R: TDLRunResult:= TDLEngine.Run(LArgs, FDir);
  var LRoot: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  try
    Assert.IsNotNull(LRoot, 'no JSON (exit ' + R.ExitCode.ToString + '); stderr: ' + R.StdErr);
    var LItems: TJSONArray:= if LRoot is TJSONArray then TJSONArray(LRoot) else LRoot.GetValue<TJSONArray>('findings');
    for var LItem: TJSONValue in LItems do
      if LItem.GetValue<string>('rule') = RULE then
        Result:= Result + [Format('%s:%d:%s', [ExtractFileName(LItem.GetValue<string>('file_path')),
          LItem.GetValue<Integer>('start_line'), RULE])];
  finally
    LRoot.Free;
  end;
end;

function TDLV220MemberOriginTest.Marked: TArray<string>;
begin
  Result:= nil;
  var LLines: TArray<string>:= TFile.ReadAllLines(TPath.Combine(FDir, F_UNIT));
  for var I: Integer:= 0 to High(LLines) do
    if LLines[I].TrimRight.EndsWith(MARK + RULE) then Result:= Result + [Format('%s:%d:%s', [F_UNIT, I + 1, RULE])];
end;

function Sorted(const pLines: TArray<string>): string;
begin
  var LCopy: TArray<string>:= Copy(pLines);
  TArray.Sort<string>(LCopy);
  Result:= string.Join(' ', LCopy);
end;

procedure TDLV220MemberOriginTest.NoOriginRowSilent;
begin
  Assert.AreEqual('', Sorted(Run(['lint-all', '--db', FDb, '--repo', FRepo])), 'no origin rows: silent');
end;

procedure TDLV220MemberOriginTest.OriginRowFires;
begin
  Assert.IsTrue(Length(Marked) >= MIN_MARKS, 'the fixture marks lines');
  Assert.AreEqual(Sorted(Marked), Sorted(Run(['lint-all', '--db', FDb, '--repo', FLinked])));
end;

procedure TDLV220MemberOriginTest.LintFileFires;
begin
  Assert.AreEqual(Sorted(Marked), Sorted(Run(['lint', TPath.Combine(FDir, F_UNIT), '--db', FDb, '--repo', FLinked])));
end;

procedure TDLV220MemberOriginTest.ReportLinksOneTable;
begin
  var LCopy: string:= TPath.Combine(FDir, 'report.dlrepo');
  TFile.Copy(FRepo, LCopy, True);
  var R: TDLRunResult:= TDLEngine.Run(['repo', SUB, '--repo', LCopy, '--db', FDb], FDir);
  Assert.AreEqual(0, R.ExitCode, R.StdOut + R.StdErr);
  Assert.Contains(R.StdOut, '@TAmountsModel.FMT -> AMOUNTS');
  Assert.Contains(R.StdOut, '@TAmountsModel.FMTNone -> -');
  Assert.Contains(R.StdOut, '@TAmountsModel.FMTTwo -> -');
  Assert.Contains(R.StdOut, '@TAmountsModel.FMTConst -> AMOUNTS', 'a request built from a unit constant');
  Assert.Contains(R.StdOut, '@TAmountsModel.FMTExpr -> -', 'a request built from a parameter stays unlinked');
  Assert.Contains(R.StdOut, '5 member datasets: 2 linked to one table, 3 not linked');
end;

procedure TDLV220MemberOriginTest.DryRunWritesNothing;
begin
  var LCopy: string:= TPath.Combine(FDir, 'dry.dlrepo');
  TFile.Copy(FRepo, LCopy, True);
  var LBefore: string:= THashSHA2.GetHashStringFromFile(LCopy);
  var R: TDLRunResult:= TDLEngine.Run(['repo', SUB, '--repo', LCopy, '--db', FDb], FDir);
  Assert.AreEqual(0, R.ExitCode, R.StdOut + R.StdErr);
  Assert.AreEqual(LBefore, THashSHA2.GetHashStringFromFile(LCopy), 'a dry run writes nothing');
  R:= TDLEngine.Run(['repo', SUB, '--repo', FLinked, '--db', FDb], FDir);
  Assert.Contains(R.StdOut, '; 0 changes', 'after --apply nothing is left to write: ' + R.StdOut);
end;

procedure TDLV220MemberOriginTest.RowsInRepository;
begin
  var LSql: string:= TPath.Combine(FDir, 'linked.sql');
  var R: TDLRunResult:= TDLEngine.Run(['repo', 'backup', '--repo', FLinked, '--format', 'sql', '--output', LSql], FDir);
  Assert.AreEqual(0, R.ExitCode, 'repo backup: ' + R.StdOut + R.StdErr);
  var T: string:= TFile.ReadAllText(LSql);
  Assert.Contains(T, '''@TAmountsModel.FMT''', 'the home of the linked table');
  Assert.Contains(T, '''TAmountsModel.LoadAmounts''', 'the fill routine');
  Assert.Contains(T, '''OTHERS''', 'the second fill of FMTTwo');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220MemberOriginTest);

end.
