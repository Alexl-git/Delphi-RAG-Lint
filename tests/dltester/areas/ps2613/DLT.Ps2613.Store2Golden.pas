unit DLT.Ps2613.Store2Golden;

/// <summary>Twin of run_v168_STORE2_golden.ps1: the golden row-identity harness over the frozen corpus. G* = the harness itself, P* = positive controls (a real difference must be found and its table named), N1 = negative control (renumbered ids compare identical).</summary>
/// <remarks>All 9 checks (1:1). Engine A against itself by default: the index is deterministic and the harness sees no difference where there is none. Spawned engine. Category ps2613.
/// Row-identity proof of a storage change, by environment variable: DLTESTER_ENGINE_EXE = the base engine, DLTESTER_GOLDEN_EXEB = the changed engine; DLTESTER_GOLDEN_CORPUS = another source folder as the corpus (G1 is then a SKIP); DLTESTER_GOLDEN_FULL = 1 builds the full corpus of the runner's -Full from git (G1 checks its pinned manifest); DLTESTER_GOLDEN_DEPTH = --deep or --shallow is passed to every index run; DLTESTER_GOLDEN_OUT = a missing or empty folder that keeps the stores, diffs and verdicts. Two existing stores are compared by DLT.Ps2613.StoreCompare.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok uses-movable-to-implementation@0925 -- REVIEWED 2026-12-23 PS26-13: the DUnitX attributes of the interface class need the unit
  DLT.T2c4.Common,
  DLT.Ps2613.GoldenStore;  // dl:unit DLT.Ps2613.GoldenStore accepted

type
  /// <summary>run_v168_STORE2_golden.ps1 twin.</summary>
  [TestFixture]
  [Category('ps2613')]
  TDLPs2613Store2GoldenTest = class
  strict private
    FRec: TC4Rec;
    procedure RunCorpus(pHarness: TGoldenHarness);
    procedure RunHarness(pHarness: TGoldenHarness);
    procedure CheckEdits(pHarness: TGoldenHarness);  // dl:ok feature-envy@42a6 -- REVIEWED 2026-12-23 PS26-13: a twin reads its verdicts from the harness by design
    procedure RunControls(pHarness: TGoldenHarness);
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]  // dl:ok repeated-string-literal@adfd -- REVIEWED 2026-12-23 PS26-13: provider name registered by DLT.T2c4.Common, every twin names it in its attribute
    procedure Ps2613Store2GoldenCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.WorkDir;

const
  G1 = 'G1 corpus (small) rebuilt from 4f1aa886e with the pinned manifest';
  G2 = 'G2 harness exits 0 (no difference, no error)';
  G3 = 'G3 fresh: IDENTICAL over > 40 tables and > 50000 rows';
  G4 = 'G4 in place: IDENTICAL';
  G5 = 'G5 the in-place edit set covers add / add routine / append / delete / DFM / shift / touch';
  G6 = 'G6 in-place DB holds the added routines + new unit and lost the deleted units';
  P1 = 'P1 one dropped call edge: exit 1, exactly table call_edges named';
  P2 = 'P2 one changed symbol row: exit 1, exactly table symbols named';
  N1 = 'N1 every files / symbols / refs id renumbered: still IDENTICAL (ids are remapped to content)';
  CORPUS_ZIP = 'tests\dltester\areas\ps2613\fixtures\golden-corpus-small.zip';
  CORPUS_MANIFEST_SHA = '7ff019a481ea894ce0fb964b1324498d2f99d5957c65d57a69f71056b95122ad';
  FULL_MANIFEST_SHA = 'e8fcbdfe54da739c3b1442e382082495b988635436f95e69c53c114cd20e0dd0';
  MIN_TABLES = 40;
  MIN_ROWS = 50000;

procedure TDLPs2613Store2GoldenTest.RunCorpus(pHarness: TGoldenHarness);
begin
  var Custom: string:= GetEnvironmentVariable('DLTESTER_GOLDEN_CORPUS');
  if Custom <> '' then
  begin
    pHarness.CopyCorpus(Custom);
    FRec.Add(G1, True, 'SKIP: DLTESTER_GOLDEN_CORPUS names another corpus: ' + Custom);
    Exit;
  end;
  var Full: Boolean:= GetEnvironmentVariable('DLTESTER_GOLDEN_FULL') = '1';
  var Sha: string:= (if Full then pHarness.UnpackFullCorpus(TDLPaths.RepoRoot) else pHarness.UnpackCorpus(TDLPaths.Repo(CORPUS_ZIP)));
  FRec.Add(G1, Sha = (if Full then FULL_MANIFEST_SHA else CORPUS_MANIFEST_SHA), 'manifest sha256 ' + Sha);
end;

procedure TDLPs2613Store2GoldenTest.RunHarness(pHarness: TGoldenHarness);
begin
  var Fresh: TGoldenResult:= pHarness.Fresh;
  FRec.Add(G3, Fresh.Identical and (Fresh.Tables > MIN_TABLES) and (Fresh.RowsA > MIN_ROWS), Fresh.Show);
  var InPlace: TGoldenResult:= pHarness.InPlace;
  FRec.Add(G4, InPlace.Identical, InPlace.Show);
  FRec.Add(G2, Fresh.Identical and InPlace.Identical, 'fresh ' + Fresh.Show + 'in place ' + InPlace.Show);
end;

procedure TDLPs2613Store2GoldenTest.CheckEdits(pHarness: TGoldenHarness);
begin
  var Missing: TArray<string>:= nil;
  for var Kind: string in ['add 1', 'addproc ', 'append ', 'delete', 'dfm ', 'shift ', 'touch '] do
    if not pHarness.Edits.Contains(Kind) then
      Missing:= Missing + [Kind];
  FRec.Add(G5, not Assigned(Missing), 'missing [' + string.Join('], [', Missing) + '] in: ' + pHarness.Edits);
  var Added: string:= pHarness.Scalar(pHarness.Store(GOLDEN_INPLACE_A), 'SELECT count(*) FROM symbols WHERE name LIKE ''GoldenEditAdded%''');
  var NewUnit: string:= pHarness.Scalar(pHarness.Store(GOLDEN_INPLACE_A), 'SELECT count(*) FROM files WHERE instr(path, ''\GoldenAdded.pas'') > 0');
  var FilesBase: string:= pHarness.Scalar(pHarness.Store('inplace\base'), 'SELECT count(*) FROM files');
  var FilesA: string:= pHarness.Scalar(pHarness.Store(GOLDEN_INPLACE_A), 'SELECT count(*) FROM files');
  FRec.Add(G6, (Added <> '0') and (NewUnit = '1') and (FilesA.ToInteger < FilesBase.ToInteger),
    Format('added routines %s, new unit %s, files base %s -> in place %s', [Added, NewUnit, FilesBase, FilesA]));
end;

procedure TDLPs2613Store2GoldenTest.RunControls(pHarness: TGoldenHarness);
begin
  var Good: string:= pHarness.Store(GOLDEN_FRESH_A);
  var Dropped: TGoldenResult:= pHarness.Compare(Good, Good, 'p1', TGoldenMutation.BySql('DELETE FROM call_edges WHERE rowid = (SELECT min(rowid) FROM call_edges)'));
  FRec.Add(P1, string.Join(',', Dropped.Differ) = 'call_edges', Dropped.Show);
  var Changed: TGoldenResult:= pHarness.Compare(Good, Good, 'p2',
    TGoldenMutation.BySql('UPDATE symbols SET end_col = end_col + 1 WHERE id = (SELECT min(id) FROM symbols WHERE kind = ''method'')'));
  FRec.Add(P2, string.Join(',', Changed.Differ) = 'symbols', Changed.Show);
  var Shifted: TGoldenResult:= pHarness.Compare(Good, Good, 'n1', TGoldenMutation.Renumbered);
  FRec.Add(N1, Shifted.Identical and (Shifted.Changed > 0), Format('%d row(s) renumbered: %s', [Shifted.Changed, Shifted.Show]));
end;

procedure TDLPs2613Store2GoldenTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var ExeB: string:= GetEnvironmentVariable('DLTESTER_GOLDEN_EXEB');
  if ExeB = '' then
    ExeB:= TDLPaths.EngineExe;
  var Keep: string:= GetEnvironmentVariable('DLTESTER_GOLDEN_OUT');
  if (Keep <> '') and TDirectory.Exists(Keep) and not TDirectory.IsEmpty(Keep) then
    raise EGoldenStore.Create('DLTESTER_GOLDEN_OUT is not empty: ' + Keep);
  var Work: string:= (if Keep = '' then TDLWorkDir.New('ps2613golden') else TPath.GetFullPath(Keep));
  TDirectory.CreateDirectory(Work);
  var Harness: TGoldenHarness:= TGoldenHarness.Create(Work, TDLPaths.EngineExe, ExeB);
  try
    Harness.Depth:= GetEnvironmentVariable('DLTESTER_GOLDEN_DEPTH');
    RunCorpus(Harness);
    try
      RunHarness(Harness);
      CheckEdits(Harness);
      RunControls(Harness);
    except
      on E: Exception do
        FRec.Add(G2, False, E.ClassName + ': ' + E.Message); // the checks not reached stay unrecorded, which is red
    end;
  finally
    Harness.Free;
    if Keep = '' then
      TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLPs2613Store2GoldenTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2613Store2GoldenTest.Ps2613Store2GoldenCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('Ps2613Store2GoldenCheck', [G1, G2, G3, G4, G5, G6, P1, P2, N1]);
  TDUnitX.RegisterTestFixture(TDLPs2613Store2GoldenTest);

end.
