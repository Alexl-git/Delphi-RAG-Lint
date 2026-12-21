unit DLT.V220perf22a.RefQuery;

/// <summary>2.2 lane PERF22A: a ref-type scan prepares its ref query once, however many files it reads (the
/// query's text no longer changes per file, so FireDAC keeps the statement); the findings stay the marker lines
/// the uncached scan reported.</summary>
/// <remarks>Fixture tests\fixtures\v210\lintspeed3c (shared with area v210lintspeed3c, read only): lib indexed as
/// the library, proj (uLs3Worker calls five routines of uLs3Helpers) as the project; the scan reads both project
/// files' refs. Category v220perf22a.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One prepare of the ref query per scan.</summary>
  [TestFixture]
  [Category('v220perf22a')]
  TDLV220perf22aRefQueryTest = class
  strict private
    FDir: string;
    FDb : string;
    FLib: string;
  public
    /// <summary>Indexes the fixture library and project once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The scan reads two files' refs (positive control: two loads, the UI-/QUIT- marker findings)
    /// and prepares the ref query once.</summary>
    [Test] procedure RefQueryPreparedOncePerScan;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  DRagLint.Core.Interfaces,
  DRagLint.Core.Model,
  DRagLint.Storage.SQLite,
  DRagLint.Lint.RefTypeRules,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  FIXTURE = 'tests\fixtures\v210\lintspeed3c';
  RULES: array[0..1] of string = ('ui-access-in-thread-typed', 'quit-from-thread');
  PROJECT_FILES = 2;
  FINDINGS_MIN = 3; { UI-1, QUIT-1, QUIT-2 of uLs3Worker.pas }

procedure TDLV220perf22aRefQueryTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v220perf22a-refquery');
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FDir, 'fx'));
  FLib:= TPath.Combine(FDir, 'lib.sqlite');
  FDb := TPath.Combine(FDir, 'proj.sqlite');
  var LRun: TDLRunResult:= TDLEngine.Run(['index', TPath.Combine(FDir, 'fx\lib'), '--db', FLib], FDir);
  Assert.IsTrue(TFile.Exists(FLib), 'library index built no DB: ' + LRun.Both);
  LRun:= TDLEngine.Run(['index', TPath.Combine(FDir, 'fx\proj'), '--db', FDb, '--library-db', FLib], FDir);
  Assert.IsTrue(TFile.Exists(FDb), 'project index built no DB: ' + LRun.Both);
end;

procedure TDLV220perf22aRefQueryTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

procedure TDLV220perf22aRefQueryTest.RefQueryPreparedOncePerScan;
begin
  var LStore: ISymbolStore:= TSQLiteSymbolStore.Create(FDb, True);
  var LLib  : ISymbolStore:= TSQLiteSymbolStore.Create(FLib, True);
  ResetRefTypeRefLoads;
  var LFindings: TArray<TLintFinding>:= CollectRefTypeRules(LStore, LLib, [RULES[0], RULES[1]], 0);
  Assert.IsTrue(Length(LFindings) >= FINDINGS_MIN, 'control: the thread rules fire on the fixture');
  Assert.AreEqual(PROJECT_FILES, RefTypeRefLoads, 'control: the scan read both project files'' refs');
  Assert.AreEqual(1, RefTypeRefPrepares, 'the ref query is prepared once per scan');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220perf22aRefQueryTest);

end.