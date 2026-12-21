unit DLT.V220perf22a.RaiseNameMemo;

/// <summary>2.2 lane PERF22A: the raise-name memo of the doc miners. `raise EFoo.Create(..)` asks the store for
/// every routine named Create (is it a class-method factory?), `raise F(..)` asks whether F is a type or a
/// routine and what a routine F returns. Inside a doc-drift run memo (TDocDrift.BeginRunMemo) each name is read
/// from a store once; outside a run every raise reads it again, as before. The mined classes are the same.</summary>
/// <remarks>Fixture tests\fixtures\v220\perf22a\proj (uP22Raise.pas): P22A raises EP22One.Create, P22B
/// EP22Two.Create, P22C TP22Maker.MakeError (a factory returning EP22Two), P22D P22Factory (a factory returning
/// EP22One). Distinct names looked up: Create, MakeError, P22Factory. Category v220perf22a.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Raise-name lookups are read once per name inside a run, and the mined classes do not change.</summary>
  [TestFixture]
  [Category('v220perf22a')]
  TDLV220perf22aRaiseNameMemoTest = class
  strict private
    FDir: string;
    FDb : string;
  public
    /// <summary>Indexes the fixture project once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Outside a run, mining the four routines twice reads the store once per lookup (10); inside a
    /// run memo the same work reads each of the three names once (3); both give EP22One / EP22Two /
    /// EP22Two / EP22One (positive control: the factory shapes resolve).</summary>
    [Test] procedure RaiseNamesReadOncePerRun;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.Core.Interfaces,
  DRagLint.Core.Model,
  DRagLint.Storage.SQLite,
  DRagLint.Doc.Facts,
  DRagLint.Doc.Drift,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  FIXTURE = 'tests\fixtures\v220\perf22a';
  ROUTINES: array[0..3] of string = ('P22A', 'P22B', 'P22C', 'P22D');
  WANT = 'P22A=EP22One;P22B=EP22Two;P22C=EP22Two;P22D=EP22One;';
  LOOKUPS_PER_PASS = 5;  { Create, Create, MakeError, P22Factory (kind) + P22Factory (factory) }
  DISTINCT_NAMES = 3;    { Create, MakeError, P22Factory }
  PASSES = 2;

/// <summary>The routine named pName that has a body, or an empty symbol.</summary>
/// <param name="pStore">The project store.</param>
/// <param name="pName">The routine name.</param>
/// <returns>The symbol; Id = 0 when none has a body.</returns>
function RoutineWithBody(const pStore: ISymbolStore; const pName: string): TSymbol;
begin
  Result:= Default(TSymbol);
  for var S: TSymbol in pStore.FindSymbolsByExactName(pName) do
    if S.ImplStartLine > 0 then Exit(S);
end;

/// <summary>Mines the four routines PASSES times and lists what each raises, as 'name=class;...'.</summary>
/// <param name="pStore">The project store.</param>
/// <returns>The last pass's answers.</returns>
function MineAll(const pStore: ISymbolStore): string;
begin
  Result:= '';
  for var LPass: Integer:= 1 to PASSES do  // dl:ok unused-loop-variable@985a -- REVIEWED 2026-12-21 LZ22-8: repeat count: the loop body is the measured operation, the index is not needed
  begin
    Result:= '';
    for var N: string in ROUTINES do
      Result:= Result + N + '=' + string.Join(',', TDocFactsBuilder.MineRaises(pStore, RoutineWithBody(pStore, N))) + ';';
  end;
end;

procedure TDLV220perf22aRaiseNameMemoTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v220perf22a-raise');
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FDir, 'fx'));
  FDb:= TPath.Combine(FDir, 'proj.sqlite');
  var LRun: TDLRunResult:= TDLEngine.Run(['index', TPath.Combine(FDir, 'fx\proj'), '--db', FDb], FDir);
  Assert.IsTrue(TFile.Exists(FDb), 'project index built no DB: ' + LRun.Both);
end;

procedure TDLV220perf22aRaiseNameMemoTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

procedure TDLV220perf22aRaiseNameMemoTest.RaiseNamesReadOncePerRun;
var
  LInRun: string;
  LInRunReads: Integer;
begin
  var LStore: ISymbolStore:= TSQLiteSymbolStore.Create(FDb, True);
  for var N: string in ROUTINES do
    Assert.IsTrue(RoutineWithBody(LStore, N).Id > 0, 'fixture routine not indexed: ' + N);
  ResetRaiseNameLookups;
  var LOutside: string:= MineAll(LStore);
  var LOutsideReads: Integer:= RaiseNameLookups;
  Assert.AreEqual(WANT, LOutside, 'control: mined classes with no run open');
  Assert.AreEqual(LOOKUPS_PER_PASS * PASSES, LOutsideReads, 'control: no run open, every raise reads the store');
  TDocDrift.BeginRunMemo;
  try
    ResetRaiseNameLookups;
    LInRun:= MineAll(LStore);
    LInRunReads:= RaiseNameLookups;
  finally
    TDocDrift.EndRunMemo;
  end;
  Assert.AreEqual(WANT, LInRun, 'mined classes inside a run memo');
  Assert.AreEqual(DISTINCT_NAMES, LInRunReads, 'inside a run each name is read from the store once');
  ResetRaiseNameLookups;
  MineAll(LStore);
  Assert.AreEqual(LOOKUPS_PER_PASS * PASSES, RaiseNameLookups, 'after EndRunMemo every raise reads the store again');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220perf22aRaiseNameMemoTest);

end.