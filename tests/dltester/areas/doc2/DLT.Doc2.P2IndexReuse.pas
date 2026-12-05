unit DLT.Doc2.P2IndexReuse;

/// <summary>Auto-Document phase 2 task 2: symbol_facts follow the symbol across an edit and reindex (mode reuse of the runner's two-mode loop).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_p2_index.ps1 (18 checks -> 18 tests). Category doc2. Mode reuse: the id is kept when the declaration is unchanged; a rename drops the old row.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_doc_p2_index.ps1 twin.</summary>
  [TestFixture]
  [Category('doc2')]
  TDLD2P2IndexReuseTest = class
  strict private
    FWork: string;
    FDb: string;
    FIdx1: Integer;
    FIdx2: Integer;
    FIdx3: Integer;
    FIdx4: Integer;
    FBefore: TArray<Integer>;
    FAfter: TArray<Integer>;
    FRen: TArray<Integer>;
    FOldGone: Boolean;
  public
    /// <summary>Stages the fixture, indexes it and runs the engine steps once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>[reuse] index p2index.pas exits 0.</summary>
    [Test] procedure IndexP2Exits0;
    /// <summary>[reuse] index anchor.pas exits 0.</summary>
    [Test] procedure IndexAnchorExits0;
    /// <summary>[reuse] DoWork: symbol found pre-edit.</summary>
    [Test] procedure PreFound;
    /// <summary>[reuse] DoWork: symbol_facts row PRESENT.</summary>
    [Test] procedure PrePresent;
    /// <summary>[reuse] DB: exactly 2 routine-with-body symbols.</summary>
    [Test] procedure PreRoutines;
    /// <summary>[reuse] DB: exactly 2 symbol_facts rows.</summary>
    [Test] procedure PreFacts;
    /// <summary>[reuse] DB: no orphan symbol_facts rows.</summary>
    [Test] procedure PreNoOrphans;
    /// <summary>[reuse] reindex p2index.pas exits 0.</summary>
    [Test] procedure ReindexExits0;
    /// <summary>[reuse] DoWork: symbol found post-edit.</summary>
    [Test] procedure PostFound;
    /// <summary>[reuse] DoWork: the id is REUSED when the declaration is unchanged (GH18-SYMID).</summary>
    [Test] procedure IdReused;
    /// <summary>[reuse] DoWork: symbol_facts row PRESENT for the current id.</summary>
    [Test] procedure PostPresent;
    /// <summary>[reuse] DB: still exactly 2 routine-with-body symbols.</summary>
    [Test] procedure PostRoutines;
    /// <summary>[reuse] DB: still exactly 2 symbol_facts rows (no orphan, no duplicate).</summary>
    [Test] procedure PostFacts;
    /// <summary>[reuse] DB: no orphan symbol_facts rows after the reindex.</summary>
    [Test] procedure PostNoOrphans;
    /// <summary>[reuse] reindex after the rename exits 0.</summary>
    [Test] procedure RenameReindexExits0;
    /// <summary>[reuse] the renamed symbol is found with a symbol_facts row.</summary>
    [Test] procedure RenamedHasRow;
    /// <summary>[reuse] the removed symbol's symbol_facts row is GONE (cascade).</summary>
    [Test] procedure RemovedRowGone;
    /// <summary>[reuse] DB: 2 symbol_facts rows and no orphans after the rename.</summary>
    [Test] procedure RenameTwoFactsNoOrphans;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.FX,
  DLT.Doc2.Util,
  DLT.WorkDir,
  DLT.Json,
  Winapi.Windows;

const
  IX_ID = 0;
  IX_PRESENT = 1;
  IX_TOTAL = 2;
  IX_ROUTINES = 3;
  IX_ORPHANS = 4;
  EXPECTED_ROUTINES = 2;
  ROUTINE_FILTER = 'kind IN (''function'',''procedure'',''method'',''constructor'',''destructor'') AND impl_start_line IS NOT NULL AND impl_start_line > 0';
  ENV_NO_REUSE = 'DRAGLINT_NO_SYMBOL_ID_REUSE';

function Scalar(const pDb, pWork, pQuery: string): Integer;
begin
  Result:= StrToIntDef(TFX.Sql(pDb, pWork, pQuery).Cell(0, 'n'), -1);
end;

function HasSymId(const pDb, pWork: string; pId: Integer): Boolean;
begin
  Result:= Scalar(pDb, pWork, Format('SELECT COUNT(*) AS n FROM symbol_facts WHERE symbol_id = %d', [pId])) > 0;
end;

function Snap(const pDb, pWork, pName: string): TArray<Integer>;  // dl:ok duplicate-code@8b7a -- REVIEWED 2026-12-04 DLINT: parallel test scenarios with the same arrange/run/assert shape, each reading against its own fixture text; a shared helper would move the per-test setup away from the assertion it explains
begin
  SetLength(Result, IX_ORPHANS + 1);
  Result[IX_ID]:= -1;
  var R: TDLSqlResult:= TFX.Sql(pDb, pWork, Format('SELECT id AS n FROM symbols WHERE name = ''%s'' AND %s', [pName, ROUTINE_FILTER]));
  if R.RowCount > 0 then Result[IX_ID]:= StrToIntDef(R.Cell(0, 'n'), -1);
  Result[IX_PRESENT]:= 0;
  if Result[IX_ID] >= 0 then
    Result[IX_PRESENT]:= Scalar(pDb, pWork, Format('SELECT COUNT(*) AS n FROM symbol_facts WHERE symbol_id = %d', [Result[IX_ID]]));
  Result[IX_TOTAL]:= Scalar(pDb, pWork, 'SELECT COUNT(*) AS n FROM symbol_facts');
  Result[IX_ROUTINES]:= Scalar(pDb, pWork, Format('SELECT COUNT(*) AS n FROM symbols WHERE %s', [ROUTINE_FILTER]));
  Result[IX_ORPHANS]:= Scalar(pDb, pWork, 'SELECT COUNT(*) AS n FROM symbol_facts sf LEFT JOIN symbols s ON s.id = sf.symbol_id WHERE s.id IS NULL');
end;

procedure TDLD2P2IndexReuseTest.SetupFixture;
begin
  var Src: string;
  FWork:= TFX.Stage('d2p2index', ['tests\autodoc\fixtures\docp2index\p2index.pas', 'tests\autodoc\fixtures\docp2index\anchor.pas'], Src);
  var P2: string:= TPath.Combine(Src, 'p2index.pas');
  var Anchor: string:= TPath.Combine(Src, 'anchor.pas');
  FDb:= TPath.Combine(FWork, 'docp2index.sqlite');
  Winapi.Windows.SetEnvironmentVariable(ENV_NO_REUSE, nil);
  try
    FIdx1:= TDLEngine.Run(['index', P2, '--db', FDb], FWork).ExitCode;
    FIdx2:= TDLEngine.Run(['index', Anchor, '--db', FDb], FWork).ExitCode;
    FBefore:= Snap(FDb, FWork, 'DoWork');
    TD2.Edit(P2, '(?m)^implementation\r?\n', 'implementation'#13#10#13#10);
    FIdx3:= TDLEngine.Run(['index', P2, '--db', FDb], FWork).ExitCode;
    FAfter:= Snap(FDb, FWork, 'DoWork');
    TD2.Edit(P2, '\bDoWork\b', 'DoWorkRenamed');
    FIdx4:= TDLEngine.Run(['index', P2, '--db', FDb], FWork).ExitCode;
    FRen:= Snap(FDb, FWork, 'DoWorkRenamed');
    FOldGone:= not HasSymId(FDb, FWork, FAfter[IX_ID]);
  finally
    Winapi.Windows.SetEnvironmentVariable(ENV_NO_REUSE, nil);
  end;
end;

procedure TDLD2P2IndexReuseTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2P2IndexReuseTest.IndexP2Exits0;
begin
  Assert.AreEqual(0, FIdx1, 'index exit');
end;

procedure TDLD2P2IndexReuseTest.IndexAnchorExits0;
begin
  Assert.AreEqual(0, FIdx2, 'index exit');
end;

procedure TDLD2P2IndexReuseTest.PreFound;
begin
  Assert.IsTrue(FBefore[IX_ID] >= 0, 'symbol id');
end;

procedure TDLD2P2IndexReuseTest.PrePresent;
begin
  Assert.AreEqual(1, FBefore[IX_PRESENT], 'rows for DoWork');
end;

procedure TDLD2P2IndexReuseTest.PreRoutines;
begin
  Assert.AreEqual(EXPECTED_ROUTINES, FBefore[IX_ROUTINES], 'routines');
end;

procedure TDLD2P2IndexReuseTest.PreFacts;
begin
  Assert.AreEqual(EXPECTED_ROUTINES, FBefore[IX_TOTAL], 'facts rows');
end;

procedure TDLD2P2IndexReuseTest.PreNoOrphans;
begin
  Assert.AreEqual(0, FBefore[IX_ORPHANS], 'orphans');
end;

procedure TDLD2P2IndexReuseTest.ReindexExits0;
begin
  Assert.AreEqual(0, FIdx3, 'index exit');
end;

procedure TDLD2P2IndexReuseTest.PostFound;
begin
  Assert.IsTrue(FAfter[IX_ID] >= 0, 'symbol id');
end;

procedure TDLD2P2IndexReuseTest.IdReused;
begin
  Assert.AreEqual(FBefore[IX_ID], FAfter[IX_ID], 'symbol id');
end;

procedure TDLD2P2IndexReuseTest.PostPresent;
begin
  Assert.AreEqual(1, FAfter[IX_PRESENT], 'rows for DoWork');
end;

procedure TDLD2P2IndexReuseTest.PostRoutines;
begin
  Assert.AreEqual(EXPECTED_ROUTINES, FAfter[IX_ROUTINES], 'routines');
end;

procedure TDLD2P2IndexReuseTest.PostFacts;
begin
  Assert.AreEqual(EXPECTED_ROUTINES, FAfter[IX_TOTAL], 'facts rows');
end;

procedure TDLD2P2IndexReuseTest.PostNoOrphans;
begin
  Assert.AreEqual(0, FAfter[IX_ORPHANS], 'orphans');
end;

procedure TDLD2P2IndexReuseTest.RenameReindexExits0;
begin
  Assert.AreEqual(0, FIdx4, 'index exit');
end;

procedure TDLD2P2IndexReuseTest.RenamedHasRow;
begin
  Assert.IsTrue((FRen[IX_ID] >= 0) and (FRen[IX_PRESENT] = 1), 'renamed symbol');
end;

procedure TDLD2P2IndexReuseTest.RemovedRowGone;
begin
  Assert.IsTrue(FOldGone, 'old symbol_facts row still present');
end;

procedure TDLD2P2IndexReuseTest.RenameTwoFactsNoOrphans;
begin
  Assert.IsTrue((FRen[IX_TOTAL] = EXPECTED_ROUTINES) and (FRen[IX_ORPHANS] = 0), 'facts/orphans after rename');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2P2IndexReuseTest);

end.
