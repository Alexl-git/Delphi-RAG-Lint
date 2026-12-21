unit DLT.V220perf22a.ClassRelations;

/// <summary>2.2 lane PERF22A: Build's cheap fact group (Overrides / Overridden by / Overload k of n) asks about
/// a method's PARENT class -- the parent symbol, its ancestors, its children, its descendant class names and their
/// symbols -- so every method of a class read the same rows again. Inside a doc-drift run memo
/// (TDocDrift.BeginRunMemo) each of those reads goes to the store once per class; outside a run every method reads
/// them again, as before. The facts are the same either way.</summary>
/// <remarks>Fixture tests\fixtures\v220\perf22a\proj (uP22Tree.pas): TP22Leaf overrides Run and Stop of TP22Root.
/// Per pass over the four methods: Leaf methods read parent, ancestors, children, descendant names (4 each), Root
/// methods those four plus the symbols named TP22Leaf (5 each) = 18; inside a run the distinct reads are 9.
/// Category v220perf22a.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Class-relation reads are kept for a run, and the facts do not change.</summary>
  [TestFixture]
  [Category('v220perf22a')]
  TDLV220perf22aClassRelationsTest = class
  strict private
    FDir: string;
    FDb : string;
  public
    /// <summary>Indexes the fixture project once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Two passes over the four methods: 36 store reads with no run open, 9 inside a run memo, and the
    /// same Overrides / Overridden by facts both times (positive control: the override pair is found).</summary>
    [Test] procedure ClassRelationsReadOncePerRun;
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
  METHODS: array[0..3] of string = ('uP22Tree.TP22Leaf.Run', 'uP22Tree.TP22Leaf.Stop', 'uP22Tree.TP22Root.Run',
    'uP22Tree.TP22Root.Stop');
  WANT = 'uP22Tree.TP22Leaf.Run>uP22Tree.TP22Root.Run<;uP22Tree.TP22Leaf.Stop>uP22Tree.TP22Root.Stop<;' +
         'uP22Tree.TP22Root.Run><uP22Tree.TP22Leaf.Run;uP22Tree.TP22Root.Stop><uP22Tree.TP22Leaf.Stop;';
  READS_PER_PASS = 18;
  DISTINCT_READS = 9;
  PASSES = 2;

/// <summary>The method whose qualified name is pQName, or an empty symbol.</summary>
/// <param name="pStore">The project store.</param>
/// <param name="pQName">The qualified name.</param>
/// <returns>The symbol; Id = 0 when not indexed.</returns>
function MethodNamed(const pStore: ISymbolStore; const pQName: string): TSymbol;
begin
  Result:= Default(TSymbol);
  var LName: string:= pQName.Substring(pQName.LastIndexOf('.') + 1);
  for var S: TSymbol in pStore.FindSymbolsByExactName(LName) do
    if SameText(S.QualifiedName, pQName) then Exit(S);
end;

/// <summary>Builds the facts of the four methods PASSES times; 'qname>overrides<overridden-by;...' of the last.</summary>
/// <param name="pStore">The project store.</param>
/// <returns>The last pass's facts.</returns>
function BuildAll(const pStore: ISymbolStore): string;
begin
  Result:= '';
  for var LPass: Integer:= 1 to PASSES do  // dl:ok unused-loop-variable@985a -- REVIEWED 2026-12-21 LZ22-8: repeat count: the loop body is the measured operation, the index is not needed
  begin
    Result:= '';
    for var Q: string in METHODS do
    begin
      var LFacts: TDocFacts:= TDocFactsBuilder.Build(pStore, MethodNamed(pStore, Q), Default(TDocHandlesOptions));
      Result:= Result + Q + '>' + LFacts.Overrides + '<' + string.Join(',', LFacts.OverriddenBy) + ';';
    end;
  end;
end;

procedure TDLV220perf22aClassRelationsTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v220perf22a-classrel');
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FDir, 'fx'));
  FDb:= TPath.Combine(FDir, 'proj.sqlite');
  var LRun: TDLRunResult:= TDLEngine.Run(['index', TPath.Combine(FDir, 'fx\proj'), '--db', FDb], FDir);
  Assert.IsTrue(TFile.Exists(FDb), 'project index built no DB: ' + LRun.Both);
end;

procedure TDLV220perf22aClassRelationsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

procedure TDLV220perf22aClassRelationsTest.ClassRelationsReadOncePerRun;
var
  LInRun: string;
  LInRunReads: Integer;
begin
  var LStore: ISymbolStore:= TSQLiteSymbolStore.Create(FDb, True);
  for var Q: string in METHODS do
    Assert.IsTrue(MethodNamed(LStore, Q).Id > 0, 'fixture method not indexed: ' + Q);
  ResetClassRelationReads;
  var LOutside: string:= BuildAll(LStore);
  var LOutsideReads: Integer:= ClassRelationReads;
  Assert.AreEqual(WANT, LOutside, 'control: facts with no run open');
  Assert.AreEqual(READS_PER_PASS * PASSES, LOutsideReads, 'control: no run open, every method reads its class again');
  TDocDrift.BeginRunMemo;
  try
    ResetClassRelationReads;
    LInRun:= BuildAll(LStore);
    LInRunReads:= ClassRelationReads;
  finally
    TDocDrift.EndRunMemo;
  end;
  Assert.AreEqual(WANT, LInRun, 'facts inside a run memo');
  Assert.AreEqual(DISTINCT_READS, LInRunReads, 'inside a run each class relation is read from the store once');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220perf22aClassRelationsTest);

end.