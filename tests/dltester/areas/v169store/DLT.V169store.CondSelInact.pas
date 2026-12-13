unit DLT.V169store.CondSelInact;

/// <summary>1.69 EXT169-STORE row COND-SEL-INACT (STORE half): an include a host reaches only through
/// an INACTIVE branch is written to file_includes_inactive, so an edit of it re-parses the host on an
/// incremental index, while file_includes (and every active-include reader) keeps the active ones only.</summary>
/// <remarks>Contract: C:\TEMP\claude\lanes\v168\EXT169-PREP\CONTRACT.txt row COND-SEL-INACT (runner
/// run_v169_EXT_COND_SEL_INACT.ps1: X1 the inactive include is recorded, X2 its edit reaches the host's
/// file_conditionals). Indexes tests\fixtures\v169\cond_sel_inact (folder mode) through TDLEngine.Run,
/// edits one include of a fresh copy, indexes it again (incremental) and reads the DB back. P1 / P2 are
/// the positive controls (the active include, which worked before 1.69); S1 pins that GetIncludeSites
/// does not see the inactive row. Category v169store.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The inactive-include rows and the incremental re-parse they drive.</summary>
  [TestFixture]
  [Category('v169store')]
  TDLV169StoreCondSelInactTest = class
  strict private
    FDir: string;
  public
    /// <summary>Creates the work folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>P1 / X1 / S1: file_includes holds act.inc only, file_includes_inactive holds inact.inc,
    /// GetIncludeSites of HostU.pas returns act.inc only.</summary>
    [Test] procedure P1_X1_S1_Rows;
    /// <summary>P2: an edit of the ACTIVE include re-parses the host (new_act in its conditionals).</summary>
    [Test] procedure P2_ActiveEditReparsesHost;
    /// <summary>X2: an edit of the INACTIVE include re-parses the host (new_inact in its conditionals).</summary>
    [Test] procedure X2_InactiveEditReparsesHost;
  end;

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
  FIXTURE   = 'tests\fixtures\v169\cond_sel_inact';
  SQL_COND  = 'SELECT c.symbol FROM file_conditionals c JOIN files f ON f.id = c.file_id ' +
    'WHERE f.path LIKE ''%HostU.pas'' AND c.symbol LIKE ''new_%'' ORDER BY c.symbol';
  EDIT_SECS = 5; { the edit's mtime lies past the first parse, whatever the clock resolution }

/// <summary>Copies the fixture to pDir\pName and indexes it (folder mode) into pDir\pName.sqlite.</summary>
function IndexCopy(const pDir, pName: string; out pWork, pDb: string): TDLRunResult;
begin
  pWork:= TPath.Combine(pDir, pName);
  pDb  := TPath.Combine(pDir, pName + '.sqlite');
  if not TDirectory.Exists(pWork) then TDirectory.Copy(TDLPaths.Repo(FIXTURE), pWork);
  Result:= TDLEngine.Run(['index', pWork, '--db', pDb, '--library-db', 'none'], pDir);
  Assert.IsTrue(TFile.Exists(pDb), pName + ': index built no DB: ' + Result.Both);
end;

/// <summary>Indexes a copy, appends a fresh IFDEF of pSymbol to its include pInc (mtime moved past
/// the parse), indexes again and returns the host's new_* conditionals.</summary>
function EditAndReindex(const pDir, pName, pInc, pSymbol: string): string;
var
  Work, Db, Path: string;
begin
  IndexCopy(pDir, pName, Work, Db);
  Path:= TPath.Combine(Work, pInc);
  TFile.AppendAllText(Path, '{$IFDEF ' + pSymbol + '}{$ENDIF}'#13#10, TEncoding.ASCII);
  TFile.SetLastWriteTime(Path, Now + EDIT_SECS / SecsPerDay);
  IndexCopy(pDir, pName, Work, Db);
  var Store: ISymbolStore:= TSQLiteSymbolStore.Create(Db, True);
  Result:= V169Rows(Store, Work, SQL_COND);
end;

procedure TDLV169StoreCondSelInactTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v169store-condselinact');
end;

procedure TDLV169StoreCondSelInactTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

procedure TDLV169StoreCondSelInactTest.P1_X1_S1_Rows;
var
  Work, Db: string;
begin
  IndexCopy(FDir, 'rows', Work, Db);
  var Store: ISymbolStore:= TSQLiteSymbolStore.Create(Db, True);
  Assert.AreEqual('act.inc', V169Rows(Store, Work, 'SELECT i.inc_path FROM file_includes i JOIN files f ' +
    'ON f.id = i.file_id WHERE f.path LIKE ''%HostU.pas'' ORDER BY i.ordinal'), 'P1: file_includes keeps the active include only');
  Assert.AreEqual('inact.inc', V169Rows(Store, Work, 'SELECT i.inc_path FROM file_includes_inactive i JOIN files f ' +
    'ON f.id = i.file_id WHERE f.path LIKE ''%HostU.pas'' ORDER BY i.ordinal'), 'X1: the inactive include is recorded');
  var HostId: Int64:= StrToInt64Def(V169Rows(Store, Work, 'SELECT id FROM files WHERE path LIKE ''%HostU.pas'''), 0);
  Assert.IsTrue(HostId > 0, 'S1: HostU.pas has a files row');
  var Sites: string:= '';
  for var Row: TFileIncludeRow in Store.GetIncludeSites(HostId) do
    Sites:= Sites + ' ' + TPath.GetFileName(Row.IncPath);
  Assert.AreEqual(' act.inc', Sites, 'S1: GetIncludeSites sees the active include only');
end;

procedure TDLV169StoreCondSelInactTest.P2_ActiveEditReparsesHost;
begin
  Assert.AreEqual('new_act', EditAndReindex(FDir, 'act', 'act.inc', 'NEW_ACT'));
end;

procedure TDLV169StoreCondSelInactTest.X2_InactiveEditReparsesHost;
begin
  Assert.AreEqual('new_inact', EditAndReindex(FDir, 'inact', 'inact.inc', 'NEW_INACT'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169StoreCondSelInactTest);

end.
