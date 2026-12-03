unit DLT.D2b2.DocDriftExtraStores;

/// <summary>document and lint-all agree on which of several --db is the PRIMARY store (run_doc_drift_extra_stores.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_drift_extra_stores.ps1 (5 checks -> 5 tests). Category d2b2.
/// First --db is the primary (owner ruling 2026-08-25). SecA holds only the target, SecB also holds the
/// caller, whose resolved edge only the primary contributes. Both section DBs are reindexed after every
/// source rewrite, because doc-drift reads the index.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Primary-store agreement of document and lint-all.</summary>
  [TestFixture]
  [Category('d2b2')]
  TDLD2b2DocDriftExtraStoresTest = class
  strict private
    FWork: string;
    FDbsExist: Boolean;
    FWroteCaller: Boolean;
    FDriftA: Boolean;
    FDriftBA: Boolean;
    FNarrowKeeps: Boolean;
  public
    /// <summary>Runs the scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>1. SANITY: both section DBs exist.</summary>
    [Test] procedure SanityBothDbsExist;
    /// <summary>2. document --db B --db A wrote a block naming B's caller.</summary>
    [Test] procedure DocumentWroteCallerBlock;
    /// <summary>3. lint-all --db A alone does not report drift on an unvouchable entry.</summary>
    [Test] procedure SingleStoreNoDrift;
    /// <summary>4. lint-all --db B --db A reports no doc-drift on the block it just wrote.</summary>
    [Test] procedure TwoStoresAgree;
    /// <summary>5. CURED: document --db A alone preserves the block written by A+B.</summary>
    [Test] procedure NarrowDocumentPreserves;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.WorkDir,
  DLT.Doc1.Util;

const
  THING = 'unit thing;'#10'interface'#10'type'#10'  TThing = class'#10'  public'#10'    procedure DoIt;'#10'  end;'#10 +
    'implementation'#10'procedure TThing.DoIt;'#10'begin'#10'end;'#10'end.'#10;
  USER = 'unit user;'#10'interface'#10'procedure Go;'#10'implementation'#10'uses'#10'  thing;'#10'procedure Go;'#10 +
    'var'#10'  T: TThing;'#10'begin'#10'  T := TThing.Create;'#10'  T.DoIt;'#10'  T.Free;'#10'end;'#10'end.'#10;
  CONFIG = '{'#13#10'  "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 },'#13#10 +
    '  "indexes": {'#13#10'    "outDir": "out",'#13#10'    "sections": ['#13#10 +
    '      { "name": "SecA", "db": "a.sqlite", "include": ["shared"] },'#13#10 +
    '      { "name": "SecB", "db": "b.sqlite", "include": ["shared", "bside"] }'#13#10'    ]'#13#10'  }'#13#10'}'#13#10;
  QNAME = 'thing.TThing.DoIt';

function Drift(const pOut: string): Boolean;
begin
  Result:= TD1.M(pOut, '(^|\n)\s*\S+thing\.pas:\d+:\d+\s+\[\w+\]\s+doc-drift\b');
end;

procedure TDLD2b2DocDriftExtraStoresTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('d2b2extrastores');
  TDirectory.CreateDirectory(FWork + '\shared');
  TDirectory.CreateDirectory(FWork + '\bside');
  var ThingFile: string:= FWork + '\shared\thing.pas';
  TD1.Put(ThingFile, THING);
  TD1.Put(FWork + '\bside\user.pas', USER);
  var Cfg: string:= FWork + '\manifest.drag-lint.json';
  TFile.WriteAllText(Cfg, CONFIG, TEncoding.ASCII);
  var DbA: string:= FWork + '\out\a.sqlite';
  var DbB: string:= FWork + '\out\b.sqlite';
  var Reindex: TProc:= procedure
    begin
      TD1.Spawn(['index', '--all', '--config', Cfg, '--only', 'SecA', '--jobs', '1'], FWork);
      TD1.Spawn(['index', '--all', '--config', Cfg, '--only', 'SecB', '--jobs', '1'], FWork);
    end;
  Reindex();
  FDbsExist:= TFile.Exists(DbA) and TFile.Exists(DbB);
  TD1.Spawn(['document', '--qname', QNAME, '--db', DbB, '--db', DbA, '--apply'], FWork);
  FWroteCaller:= TD1.M(TD1.Get(ThingFile), '(Called from|Used by)[^\r\n]*Go');
  Reindex();
  FDriftA:= Drift(TD1.Spawn(['lint-all', '--db', DbA, '--quiet'], FWork).Both);
  FDriftBA:= Drift(TD1.Spawn(['lint-all', '--db', DbB, '--db', DbA, '--quiet'], FWork).Both);
  TD1.Spawn(['document', '--qname', QNAME, '--db', DbA, '--apply'], FWork);
  FNarrowKeeps:= TD1.M(TD1.Get(ThingFile), '(Called from|Used by)[^\r\n]*Go');
end;

procedure TDLD2b2DocDriftExtraStoresTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2b2DocDriftExtraStoresTest.SanityBothDbsExist;
begin
  Assert.IsTrue(FDbsExist, 'a.sqlite / b.sqlite missing');
end;

procedure TDLD2b2DocDriftExtraStoresTest.DocumentWroteCallerBlock;
begin
  Assert.IsTrue(FWroteCaller, 'no managed block naming the caller');
end;

procedure TDLD2b2DocDriftExtraStoresTest.SingleStoreNoDrift;
begin
  Assert.IsFalse(FDriftA, 'dbA cannot see the bside caller, so its absence is a blind spot, not evidence');
end;

procedure TDLD2b2DocDriftExtraStoresTest.TwoStoresAgree;
begin
  Assert.IsFalse(FDriftBA, 'doc-drift still reported on the block just written by the same two stores');
end;

procedure TDLD2b2DocDriftExtraStoresTest.NarrowDocumentPreserves;
begin
  Assert.IsTrue(FNarrowKeeps, 'the narrow invocation destroyed the block');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b2DocDriftExtraStoresTest);

end.
