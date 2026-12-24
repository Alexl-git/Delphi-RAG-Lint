unit DLT.Ps2613.StoreCompare;

/// <summary>Compares two existing index stores row by row: the command-line compare of the retired golden_store_diff.ps1 (-CompareDbA / -CompareDbB with -Root, -PerturbB, -RenumberB, -KeepVersionStamps), asked for by environment variable, and the checks that the compare itself works.</summary>
/// <remarks>On demand: DLTESTER_GOLDEN_DBA and DLTESTER_GOLDEN_DBB = the two stores (opened read-only); DLTESTER_GOLDEN_ROOT = the folder both were indexed from; DLTESTER_GOLDEN_SQL = SQL run on a COPY of B first; DLTESTER_GOLDEN_RENUMBER = 1 shifts the ids of a copy of B; DLTESTER_GOLDEN_STAMPS = 1 compares the version stamps too; DLTESTER_GOLDEN_OUT = a folder that keeps the diff files.
/// Run it alone: DLTester1.exe --run:DLT.Ps2613.StoreCompare.TDLPs2613StoreCompareTest.RequestedStoresAreIdentical. Spawned engine for the small stores of the checks. Category ps2613.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Ps2613.GoldenStore;

type
  /// <summary>One compare as the caller asks for it.</summary>
  TGoldenCompareRequest = record
    /// <summary>Store A.</summary>
    DbA: string;
    /// <summary>Store B; never written to.</summary>
    DbB: string;
    /// <summary>The indexed folder, cut from every path ('' = nothing is cut).</summary>
    Root: string;
    /// <summary>What to do to a copy of B first.</summary>
    Mutation: TGoldenMutation;
    /// <summary>Compare the version stamps instead of masking them.</summary>
    KeepVersionStamps: Boolean;
    /// <summary>Reads the request from the DLTESTER_GOLDEN_* variables.</summary>
    /// <returns>The request; DbA and DbB are '' when none was asked for.</returns>
    class function FromEnvironment: TGoldenCompareRequest; static;
    /// <summary>Runs the compare.</summary>
    /// <param name="pWork">An existing folder for the diff files and the copy of B.</param>
    /// <returns>The verdict.</returns>
    /// <exception cref="EGoldenStore">A store is missing or cannot be read, or the mutation changed no row.</exception>
    function Run(const pWork: string): TGoldenResult;
  end;

  /// <summary>The two-store compare and its checks.</summary>
  [TestFixture]
  [Category('ps2613')]
  TDLPs2613StoreCompareTest = class
  strict private
    FWork: string;
    FDeep: TGoldenHarness;
    function Request(const pSql: string): TGoldenCompareRequest;
  public
    /// <summary>Indexes a two-unit corpus once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the stores.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The compare the environment asks for finds no difference; SKIP when none is asked for.</summary>
    [Test] procedure RequestedStoresAreIdentical;
    /// <summary>A store equals itself, also with every id renumbered.</summary>
    [Test] procedure SameStoreIsIdentical;
    /// <summary>One changed symbol row names exactly table symbols, and the indexed folder is cut from the reported rows; without a root it is not (control).</summary>
    [Test] procedure ChangedRowIsNamedWithoutRoot;
    /// <summary>A changed indexer_fingerprint is masked by default and names exactly schema_meta when the version stamps are kept.</summary>
    [Test] procedure VersionStampsAreMaskedUnlessKept;
    /// <summary>A missing store raises EGoldenStore instead of giving a verdict.</summary>
    [Test] procedure MissingStoreRaises;
    /// <summary>Depth reaches the engine: the same corpus gives fewer refs with --shallow than with --deep.</summary>
    [Test] procedure ShallowIndexHoldsFewerRefs;
    /// <summary>Every DLTESTER_GOLDEN_* variable arrives in the request.</summary>
    [Test] procedure RequestIsReadFromEnvironment;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.WorkDir;

const
  VAR_DBA = 'DLTESTER_GOLDEN_DBA';
  VAR_DBB = 'DLTESTER_GOLDEN_DBB';
  VAR_ROOT = 'DLTESTER_GOLDEN_ROOT';
  VAR_SQL = 'DLTESTER_GOLDEN_SQL';
  VAR_RENUMBER = 'DLTESTER_GOLDEN_RENUMBER';
  VAR_STAMPS = 'DLTESTER_GOLDEN_STAMPS';
  VAR_OUT = 'DLTESTER_GOLDEN_OUT';
  SWITCH_ON = '1';
  BASE_UNIT = 'unit GoldenBase;'#13#10#13#10'interface'#13#10#13#10'var'#13#10'  GCount: Integer;'#13#10#13#10 +
    'function Twice(const pValue: Integer): Integer;'#13#10#13#10'implementation'#13#10#13#10 +
    'function Twice(const pValue: Integer): Integer;'#13#10'begin'#13#10'  Result := pValue * 2;'#13#10'end;'#13#10#13#10'end.'#13#10;
  USER_UNIT = 'unit GoldenUser;'#13#10#13#10'interface'#13#10#13#10'procedure Run;'#13#10#13#10'implementation'#13#10#13#10'uses'#13#10'  GoldenBase;'#13#10#13#10 +
    'procedure Run;'#13#10'begin'#13#10'  GCount := Twice(GCount);'#13#10'end;'#13#10#13#10'end.'#13#10;
  COUNT_REFS = 'SELECT count(*) FROM refs';
  CHANGE_SYMBOL = 'UPDATE symbols SET end_col = end_col + 1 WHERE id = (SELECT min(id) FROM symbols WHERE name = ''Twice'')';

{ TGoldenCompareRequest }

class function TGoldenCompareRequest.FromEnvironment: TGoldenCompareRequest;
begin
  Result.DbA:= GetEnvironmentVariable(VAR_DBA);
  Result.DbB:= GetEnvironmentVariable(VAR_DBB);
  Result.Root:= GetEnvironmentVariable(VAR_ROOT);
  Result.Mutation:= TGoldenMutation.BySql(GetEnvironmentVariable(VAR_SQL));
  Result.Mutation.Renumber:= GetEnvironmentVariable(VAR_RENUMBER) = SWITCH_ON;
  Result.KeepVersionStamps:= GetEnvironmentVariable(VAR_STAMPS) = SWITCH_ON;
end;

function TGoldenCompareRequest.Run(const pWork: string): TGoldenResult;
begin
  for var Store: string in [DbA, DbB] do
    if not TFile.Exists(Store) then
      raise EGoldenStore.Create('store not found: "' + Store + '"');
  if Mutation.Renumber and (Mutation.Sql <> '') then
    raise EGoldenStore.Create('renumbering and SQL cannot be asked for together');
  var Harness: TGoldenHarness:= TGoldenHarness.Create(pWork, TDLPaths.EngineExe, TDLPaths.EngineExe);
  try
    Harness.Root:= Root;
    Harness.KeepVersionStamps:= KeepVersionStamps;
    Result:= Harness.Compare(DbA, DbB, 'compare-' + TGUID.NewGuid.ToString, Mutation);
  finally
    Harness.Free;
  end;
end;

{ a harness over the two-unit corpus, indexed }
function IndexedHarness(const pWork, pCorpus, pDepth: string): TGoldenHarness;
begin
  TDirectory.CreateDirectory(pWork);
  Result:= TGoldenHarness.Create(pWork, TDLPaths.EngineExe, TDLPaths.EngineExe);
  try
    Result.Depth:= pDepth;
    Result.CopyCorpus(pCorpus);
    Result.Fresh;
  except
    Result.Free;
    raise;
  end;
end;

{ TDLPs2613StoreCompareTest }

procedure TDLPs2613StoreCompareTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('ps2613compare');
  var Corpus: string:= TPath.Combine(FWork, 'units');
  TDirectory.CreateDirectory(Corpus);
  TFile.WriteAllText(TPath.Combine(Corpus, 'GoldenBase.pas'), BASE_UNIT, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Corpus, 'GoldenUser.pas'), USER_UNIT, TEncoding.ASCII);
  FDeep:= IndexedHarness(TPath.Combine(FWork, 'deep'), Corpus, '--deep');
end;

procedure TDLPs2613StoreCompareTest.TearDownFixture;
begin
  FDeep.Free;
  TDLWorkDir.Drop(FWork);
end;

function TDLPs2613StoreCompareTest.Request(const pSql: string): TGoldenCompareRequest;
begin
  Result.DbA:= FDeep.Store(GOLDEN_FRESH_A);
  Result.DbB:= Result.DbA;
  Result.Root:= FDeep.Root;
  Result.Mutation:= TGoldenMutation.BySql(pSql);
  Result.KeepVersionStamps:= False;
end;

procedure TDLPs2613StoreCompareTest.RequestedStoresAreIdentical;
begin
  var Asked: TGoldenCompareRequest:= TGoldenCompareRequest.FromEnvironment;
  if (Asked.DbA = '') and (Asked.DbB = '') then
    Assert.Pass('SKIP: ' + VAR_DBA + ' / ' + VAR_DBB + ' name no stores');
  var Keep: string:= GetEnvironmentVariable(VAR_OUT);
  var OutDir: string:= (if Keep = '' then TPath.Combine(FWork, 'requested') else TPath.GetFullPath(Keep));
  TDirectory.CreateDirectory(OutDir);
  var Verdict: TGoldenResult:= Asked.Run(OutDir);
  Assert.IsTrue(Verdict.Identical, Verdict.Show);
end;

procedure TDLPs2613StoreCompareTest.SameStoreIsIdentical;
begin
  var Same: TGoldenResult:= Request('').Run(FWork);
  Assert.IsTrue(Same.Identical and (Same.RowsA > 0), Same.Show);
  var Shifted: TGoldenCompareRequest:= Request('');
  Shifted.Mutation:= TGoldenMutation.Renumbered;
  var Verdict: TGoldenResult:= Shifted.Run(FWork);
  Assert.IsTrue(Verdict.Identical and (Verdict.Changed > 0), Verdict.Show);
end;

procedure TDLPs2613StoreCompareTest.ChangedRowIsNamedWithoutRoot;
begin
  var Asked: TGoldenCompareRequest:= Request(CHANGE_SYMBOL);
  var Verdict: TGoldenResult:= Asked.Run(FWork);
  Assert.AreEqual('symbols', string.Join(',', Verdict.Differ), Verdict.Show);
  Assert.IsTrue(Verdict.Detail.Contains('GoldenBase.pas'), 'the changed row names its file: ' + Verdict.Detail);
  var Folder: string:= Asked.Root.Replace('\', '\\'); { a dumped cell doubles the backslash }
  Assert.IsFalse(Verdict.Detail.Contains(Folder), 'the root is cut: ' + Verdict.Detail);
  Asked.Root:= '';
  Verdict:= Asked.Run(FWork);
  Assert.IsTrue(Verdict.Detail.Contains(Folder), 'CONTROL: without a root the folder stays: ' + Verdict.Detail);
end;

procedure TDLPs2613StoreCompareTest.VersionStampsAreMaskedUnlessKept;
begin
  var Asked: TGoldenCompareRequest:= Request('UPDATE schema_meta SET value = ''another engine'' WHERE key = ''indexer_fingerprint''');
  var Verdict: TGoldenResult:= Asked.Run(FWork);
  Assert.IsTrue(Verdict.Identical and (Verdict.Changed = 1), 'masked by default: ' + Verdict.Show);
  Asked.KeepVersionStamps:= True;
  Verdict:= Asked.Run(FWork);
  Assert.AreEqual('schema_meta', string.Join(',', Verdict.Differ), 'kept: ' + Verdict.Show);
end;

procedure TDLPs2613StoreCompareTest.MissingStoreRaises;
begin
  var Asked: TGoldenCompareRequest:= Request('');
  Asked.DbB:= TPath.Combine(FWork, 'no-such.sqlite');
  Assert.WillRaise(
    procedure
    begin
      Asked.Run(FWork);
    end, EGoldenStore);
end;

procedure TDLPs2613StoreCompareTest.ShallowIndexHoldsFewerRefs;
begin
  var Shallow: TGoldenHarness:= IndexedHarness(TPath.Combine(FWork, 'shallow'), TPath.Combine(FWork, 'units'), '--shallow');
  try
    var Few: Integer:= Shallow.Scalar(Shallow.Store(GOLDEN_FRESH_A), COUNT_REFS).ToInteger;
    var Usage: Integer:= FDeep.Scalar(FDeep.Store(GOLDEN_FRESH_A), COUNT_REFS).ToInteger;
    Assert.IsTrue(Usage > Few, Format('refs deep %d, shallow %d', [Usage, Few]));
  finally
    Shallow.Free;
  end;
end;

procedure TDLPs2613StoreCompareTest.RequestIsReadFromEnvironment;
const
  CVars: array [0 .. 5] of string = (VAR_DBA, VAR_DBB, VAR_ROOT, VAR_SQL, VAR_RENUMBER, VAR_STAMPS);
  CValues: array [0 .. 5] of string = ('a.sqlite', 'b.sqlite', 'C:\src', 'DELETE FROM refs', SWITCH_ON, SWITCH_ON);
begin
  var Saved: array [0 .. 5] of string;
  for var I: Integer:= 0 to High(CVars) do
  begin
    Saved[I]:= GetEnvironmentVariable(CVars[I]);
    SetEnvironmentVariable(PChar(CVars[I]), PChar(CValues[I]));
  end;
  try
    var Asked: TGoldenCompareRequest:= TGoldenCompareRequest.FromEnvironment;
    Assert.AreEqual(string.Join('|', ['a.sqlite', 'b.sqlite', 'C:\src', 'DELETE FROM refs']), string.Join('|', [Asked.DbA, Asked.DbB, Asked.Root, Asked.Mutation.Sql]));
    Assert.IsTrue(Asked.Mutation.Renumber and Asked.KeepVersionStamps, 'both switches are on');
  finally
    for var I: Integer:= 0 to High(CVars) do
      SetEnvironmentVariable(PChar(CVars[I]), if Saved[I] = '' then nil else PChar(Saved[I]));
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLPs2613StoreCompareTest);

end.
