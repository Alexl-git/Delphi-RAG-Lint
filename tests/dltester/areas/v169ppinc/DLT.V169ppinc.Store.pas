unit DLT.V169ppinc.Store;

/// <summary>1.69 PP-INC (STORE half): the conditional branches INSIDE an include are stored per
/// distinct host answer -- pp_inc_variants / pp_inc_regions / pp_inc_hosts -- and read back by
/// ISymbolStore.GetIncludeRegionVariants.</summary>
/// <remarks>Indexes tests\fixtures\v169\pp_inc_hosts (folder mode) through TDLEngine.Run: ppi.inc
/// ({$IFDEF PPI_ON} lines 2-4, {$ELSE} lines 4-6) is included by HostA and HostC with PPI_ON and by
/// HostB without; plain.inc has no conditionals. P1 is the positive control (file_includes, which
/// worked before 1.69); X1 the two answers with their hosts; X2 the bound (2 variants, 3 links, 4
/// branch rows, none for plain.inc); X3 an incremental edit that makes HostB agree folds the answers
/// into one and sweeps the orphan. Category v169ppinc.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The include-region rows, their de-duplication and their incremental replace.</summary>
  [TestFixture]
  [Category('v169ppinc')]
  TDLV169PpIncStoreTest = class
  strict private
    FDir: string;
  public
    /// <summary>Creates the work folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>P1: HostB's file_includes row for ppi.inc (control).</summary>
    [Test] procedure P1_FileIncludesControl;
    /// <summary>X1: ppi.inc has two answers -- HostA+HostC (IFDEF active, ELSE inactive) and HostB
    /// (IFDEF inactive, ELSE active).</summary>
    [Test] procedure X1_TwoAnswersWithHosts;
    /// <summary>X2: 2 variants, 3 host links, 4 branch rows; plain.inc costs nothing.</summary>
    [Test] procedure X2_BoundedRows;
    /// <summary>X3: HostB gains PPI_ON -> one answer with three hosts; the old variant is swept.</summary>
    [Test] procedure X3_IncrementalFoldAndSweep;
  end;

/// <summary>Copies the pp_inc_hosts fixture to pDir\pName and indexes it (folder mode).</summary>
/// <param name="pDir">The work folder.</param>
/// <param name="pName">The copy's name (also the DB's base name).</param>
/// <param name="pWork">Out: the copy's folder.</param>
/// <param name="pDb">Out: the DB path (pDir\pName.sqlite).</param>
procedure PpIncIndexCopy(const pDir, pName: string; out pWork, pDb: string);

/// <summary>The variants of one include as text: per variant `host,host=b0:A|b1:I` joined by ' / '
/// (host file names, branch number, A = active, I = inactive), in GetIncludeRegionVariants order.</summary>
/// <param name="pDb">The index.</param>
/// <param name="pInc">The include's path.</param>
/// <returns>The text; '' when no variant.</returns>
function PpIncVariantsText(const pDb, pInc: string): string;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.Core.Interfaces,
  DRagLint.Core.Model,
  DRagLint.Storage.SQLite,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir,
  DLT.V169store.FwRec3;

const
  FIXTURE   = 'tests\fixtures\v169\pp_inc_hosts';
  EDIT_SECS = 5; { the edit's mtime lies past the first parse, whatever the clock resolution }
  ANSWER_ON = 'HostA.pas,HostC.pas=b0:A|b1:I';
  ANSWER_OFF= 'HostB.pas=b0:I|b1:A';

procedure PpIncIndexCopy(const pDir, pName: string; out pWork, pDb: string);
begin
  pWork:= TPath.Combine(pDir, pName);
  pDb  := TPath.Combine(pDir, pName + '.sqlite');
  if not TDirectory.Exists(pWork) then TDirectory.Copy(TDLPaths.Repo(FIXTURE), pWork);
  var R: TDLRunResult:= TDLEngine.Run(['index', pWork, '--db', pDb, '--library-db', 'none'], pDir);
  Assert.IsTrue(TFile.Exists(pDb), pName + ': index built no DB: ' + R.Both);
end;

function PpIncVariantsText(const pDb, pInc: string): string;
begin
  Result:= '';
  var Store: ISymbolStore:= TSQLiteSymbolStore.Create(pDb, True);
  for var V: TPpIncVariant in Store.GetIncludeRegionVariants(pInc) do
  begin
    var Hosts: string:= '';
    for var H: string in V.Hosts do Hosts:= Hosts + (if Hosts = '' then '' else ',') + TPath.GetFileName(H);
    var Regs: string:= '';
    for var R: TPpRegionRow in V.Regions do
      Regs:= Regs + (if Regs = '' then '' else '|') + 'b' + IntToStr(R.Branch) + ':' + (if R.Active then 'A' else 'I');
    Result:= Result + (if Result = '' then '' else ' / ') + Hosts + '=' + Regs;
  end;
end;

procedure TDLV169PpIncStoreTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v169ppinc-store');
end;

procedure TDLV169PpIncStoreTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

procedure TDLV169PpIncStoreTest.P1_FileIncludesControl;
var
  Work, Db: string;
begin
  PpIncIndexCopy(FDir, 'p1', Work, Db);
  var Store: ISymbolStore:= TSQLiteSymbolStore.Create(Db, True);
  Assert.AreEqual('ppi.inc', V169Rows(Store, Work, 'SELECT i.inc_path FROM file_includes i JOIN files f ' +
    'ON f.id = i.file_id WHERE f.path LIKE ''%HostB.pas'' ORDER BY i.ordinal'), 'P1: HostB includes ppi.inc');
end;

procedure TDLV169PpIncStoreTest.X1_TwoAnswersWithHosts;
var
  Work, Db: string;
begin
  PpIncIndexCopy(FDir, 'x1', Work, Db);
  Assert.AreEqual(ANSWER_ON + ' / ' + ANSWER_OFF, PpIncVariantsText(Db, TPath.Combine(Work, 'ppi.inc')),
    'X1: one answer per distinct define context, each with its hosts');
  Assert.AreEqual('', PpIncVariantsText(Db, TPath.Combine(Work, 'plain.inc')), 'X1: plain.inc has no conditionals, no answer');
end;

procedure TDLV169PpIncStoreTest.X2_BoundedRows;
var
  Work, Db: string;
begin
  PpIncIndexCopy(FDir, 'x2', Work, Db);
  var Store: ISymbolStore:= TSQLiteSymbolStore.Create(Db, True);
  Assert.AreEqual('2:3:4', V169Rows(Store, Work, 'SELECT (SELECT count(*) FROM pp_inc_variants), ' +
    '(SELECT count(*) FROM pp_inc_hosts), (SELECT count(*) FROM pp_inc_regions)'),
    'X2: variants:links:branch rows -- three hosts share two answers');
end;

procedure TDLV169PpIncStoreTest.X3_IncrementalFoldAndSweep;
var
  Work, Db: string;
begin
  PpIncIndexCopy(FDir, 'x3', Work, Db);
  var HostB: string:= TPath.Combine(Work, 'HostB.pas');
  TFile.WriteAllText(HostB, TFile.ReadAllText(HostB).Replace('interface', '{$DEFINE PPI_ON}'#13#10#13#10'interface'), TEncoding.ASCII);
  TFile.SetLastWriteTime(HostB, Now + EDIT_SECS / SecsPerDay);
  PpIncIndexCopy(FDir, 'x3', Work, Db);
  Assert.AreEqual('HostA.pas,HostB.pas,HostC.pas=b0:A|b1:I', PpIncVariantsText(Db, TPath.Combine(Work, 'ppi.inc')),
    'X3: HostB now agrees -> one answer, three hosts');
  var Store: ISymbolStore:= TSQLiteSymbolStore.Create(Db, True);
  Assert.AreEqual('1:2', V169Rows(Store, Work, 'SELECT (SELECT count(*) FROM pp_inc_variants), (SELECT count(*) FROM pp_inc_regions)'),
    'X3: the variant no host links any more is swept with its branch rows');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169PpIncStoreTest);

end.
