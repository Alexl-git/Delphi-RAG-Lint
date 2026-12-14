unit DLT.V169store.IncQname;

/// <summary>1.69 EXT169-STORE row INC-QNAME (STORE half): the declarations of an include belong to
/// its host unit -- qualified under it, parented to its unit row -- and the interface half
/// (incDecl.inc) and the implementation half (incImpl.inc) of one routine are ONE symbol, so the
/// host's call binds 'certain'.</summary>
/// <remarks>Contract: C:\TEMP\claude\lanes\archive\v168\EXT169-PREP\CONTRACT.txt row INC-QNAME (runner
/// run_v169_EXT_INC_QNAME.ps1: X1 IncConst qualified, X2 one IncProc row, X3 the call bound, X4 the
/// edge certain). Indexes tests\fixtures\v169\inc_qname in PROJECT mode (the host's include context)
/// through TDLEngine.Run and reads the DB back. P1 / P2 / P3 are positive controls that held before
/// 1.69 (file_includes host + section, the IncConst read bound, the program's call of Outer certain).
/// X6 re-indexes after an edit of incImpl.inc (incremental, the symbol-id reuse path). Category
/// v169store.</remarks>

interface

uses
  DUnitX.TestFramework,
  DRagLint.Core.Interfaces;

type
  /// <summary>Host-unit qualification and decl/impl pairing of include declarations.</summary>
  [TestFixture]
  [Category('v169store')]
  TDLV169StoreIncQnameTest = class
  strict private
    FDir  : string;
    FWork : string;
    FStore: ISymbolStore;
  public
    /// <summary>Indexes one copy of the fixture (project mode).</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the store and the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>P1: file_includes records incDecl.inc (interface) and incImpl.inc (implementation).</summary>
    [Test] procedure P1_IncludeSites;
    /// <summary>P2: the host's read of IncConst is bound to the const of incDecl.inc.</summary>
    [Test] procedure P2_IncConstReadBound;
    /// <summary>P3: the program's call of Outer has one 'certain' edge to uInc.Outer.</summary>
    [Test] procedure P3_OuterEdgeCertain;
    /// <summary>X1: the const is stored as uInc.IncConst (file incDecl.inc).</summary>
    [Test] procedure X1_IncConstQualified;
    /// <summary>X2: ONE procedure uInc.IncProc, with impl_start_line &gt; 0.</summary>
    [Test] procedure X2_OneIncProc;
    /// <summary>X3: the host's call IncProc (uInc.pas:14) is bound to uInc.IncProc.</summary>
    [Test] procedure X3_CallBound;
    /// <summary>X4: that call has one call edge, to uInc.IncProc, 'certain'.</summary>
    [Test] procedure X4_EdgeCertain;
    /// <summary>X5: the include's top-level rows are parented to the host's unit row.</summary>
    [Test] procedure X5_ParentIsHostUnit;
    /// <summary>X6: after an edit of incImpl.inc and an incremental index, still one uInc.IncProc
    /// with its body, and the call edge stays 'certain'.</summary>
    [Test] procedure X6_IncrementalKeepsPair;
    /// <summary>X7 (EXT169-PIN): a body read takes the file its lines belong to -- uInc.IncProc carries
    /// impl_file_id = incImpl.inc, and GetSymbolSlice (context bundle, slice verb, MCP) shows the body
    /// from incImpl.inc, never a stale-anchor refusal read off uInc.pas.</summary>
    [Test] procedure X7_BodyReadFromItsFile;
    /// <summary>X8 (REV-EXT): an edit of the HOST alone keeps the pairing (impl lines + impl_file_id).</summary>
    [Test] procedure X8_HostEditKeepsPair;
    /// <summary>X9 (REV-EXT): renaming the routine in incImpl.inc drops the old pairing -- the declaration
    /// keeps no impl lines into the include.</summary>
    [Test] procedure X9_IncludeRenameUnpairs;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.Storage.SQLite,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir,
  DLT.V169store.FwRec3;

const
  FIXTURE   = 'tests\fixtures\v169\inc_qname';
  EDIT_SECS = 5; { the edit's mtime lies past the first parse, whatever the clock resolution }
  SQL_INCPROC = 'SELECT s.qualified_name, s.impl_start_line > 0 FROM symbols s WHERE s.name = ''IncProc'' ' +
    'AND s.kind = ''procedure'' ORDER BY s.id';
  SQL_EDGE = 'SELECT t.qualified_name, e.confidence FROM refs r JOIN files f ON f.id = r.file_id ' +
    'JOIN call_edges e ON e.ref_id = r.id JOIN symbols t ON t.id = e.target_symbol_id ' +
    'WHERE f.path LIKE ''%uInc.pas'' AND r.name_text = ''IncProc'' AND r.start_line = 14';

/// <summary>Copies the fixture to pDir\pName and indexes it in project mode into pDir\pName.sqlite.</summary>
function IndexCopy(const pDir, pName: string; out pWork, pDb: string): TDLRunResult;
begin
  pWork:= TPath.Combine(pDir, pName);
  pDb  := TPath.Combine(pDir, pName + '.sqlite');
  if not TDirectory.Exists(pWork) then TDirectory.Copy(TDLPaths.Repo(FIXTURE), pWork);
  Result:= TDLEngine.Run(['index', '--project', TPath.Combine(pWork, 'IncProj.dpr'), '--db', pDb,
    '--library-db', 'none'], pDir);
  Assert.IsTrue(TFile.Exists(pDb), pName + ': index built no DB: ' + Result.Both);
end;

procedure TDLV169StoreIncQnameTest.SetupFixture;
var
  Db: string;
begin
  FDir:= TDLWorkDir.New('v169store-incqname');
  IndexCopy(FDir, 'fx', FWork, Db);
  FStore:= TSQLiteSymbolStore.Create(Db, True);
end;

procedure TDLV169StoreIncQnameTest.TearDownFixture;
begin
  FStore:= nil;
  TDLWorkDir.Drop(FDir);
end;

procedure TDLV169StoreIncQnameTest.P1_IncludeSites;
begin
  Assert.AreEqual('incDecl.inc:interface incImpl.inc:implementation', V169Rows(FStore, FWork,
    'SELECT i.inc_path, i.section FROM file_includes i JOIN files f ON f.id = i.file_id ' +
    'WHERE f.path LIKE ''%uInc.pas'' ORDER BY i.ordinal'));
end;

procedure TDLV169StoreIncQnameTest.P2_IncConstReadBound;
begin
  Assert.AreEqual('incDecl.inc', V169Rows(FStore, FWork, 'SELECT sf.path FROM refs r JOIN files f ON f.id = r.file_id ' +
    'JOIN symbols s ON s.id = r.symbol_id JOIN files sf ON sf.id = s.file_id ' +
    'WHERE f.path LIKE ''%uInc.pas'' AND r.name_text = ''IncConst'''));
end;

procedure TDLV169StoreIncQnameTest.P3_OuterEdgeCertain;
begin
  Assert.AreEqual('uInc.Outer:certain', V169Rows(FStore, FWork, 'SELECT t.qualified_name, e.confidence FROM refs r ' +
    'JOIN call_edges e ON e.ref_id = r.id JOIN symbols t ON t.id = e.target_symbol_id WHERE r.name_text = ''Outer'''));
end;

procedure TDLV169StoreIncQnameTest.X1_IncConstQualified;
begin
  Assert.AreEqual('uInc.IncConst:incDecl.inc', V169Rows(FStore, FWork, 'SELECT s.qualified_name, f.path FROM symbols s ' +
    'JOIN files f ON f.id = s.file_id WHERE s.name = ''IncConst'' AND s.kind = ''const'''));
end;

procedure TDLV169StoreIncQnameTest.X2_OneIncProc;
begin
  Assert.AreEqual('uInc.IncProc:1', V169Rows(FStore, FWork, SQL_INCPROC));
end;

procedure TDLV169StoreIncQnameTest.X3_CallBound;
begin
  Assert.AreEqual('uInc.IncProc', V169Rows(FStore, FWork, 'SELECT s.qualified_name FROM refs r ' +
    'JOIN files f ON f.id = r.file_id JOIN symbols s ON s.id = r.symbol_id ' +
    'WHERE f.path LIKE ''%uInc.pas'' AND r.name_text = ''IncProc'' AND r.start_line = 14'));
end;

procedure TDLV169StoreIncQnameTest.X4_EdgeCertain;
begin
  Assert.AreEqual('uInc.IncProc:certain', V169Rows(FStore, FWork, SQL_EDGE));
end;

procedure TDLV169StoreIncQnameTest.X5_ParentIsHostUnit;
begin
  Assert.AreEqual('IncConst:unit:uInc IncProc:unit:uInc', V169Rows(FStore, FWork,
    'SELECT s.name, p.kind, p.name FROM symbols s JOIN files f ON f.id = s.file_id ' +
    'LEFT JOIN symbols p ON p.id = s.parent_id WHERE f.path LIKE ''%.inc'' ORDER BY s.name'));
end;

procedure TDLV169StoreIncQnameTest.X6_IncrementalKeepsPair;
var
  Work, Db, Path: string;
begin
  IndexCopy(FDir, 'incr', Work, Db);
  Path:= TPath.Combine(Work, 'incImpl.inc');
  TFile.AppendAllText(Path, '{ edited }'#13#10, TEncoding.ASCII);
  TFile.SetLastWriteTime(Path, Now + EDIT_SECS / SecsPerDay);
  IndexCopy(FDir, 'incr', Work, Db);
  var Store: ISymbolStore:= TSQLiteSymbolStore.Create(Db, True);
  Assert.AreEqual('uInc.IncProc:1', V169Rows(Store, Work, SQL_INCPROC), 'X6: one paired IncProc after the edit');
  Assert.AreEqual('uInc.IncProc:certain', V169Rows(Store, Work, SQL_EDGE), 'X6: the call edge after the edit');
end;

procedure TDLV169StoreIncQnameTest.X7_BodyReadFromItsFile;
var
  Kinds, Body: string;
begin
  Assert.AreEqual('incImpl.inc', V169Rows(FStore, FWork, 'SELECT f.path FROM symbols s JOIN files f ON f.id = s.impl_file_id ' +
    'WHERE s.qualified_name = ''uInc.IncProc'''), 'X7: impl_file_id names the include');
  Kinds:= '';
  Body := '';
  for var C in FStore.GetSymbolSlice('uInc.IncProc') do
  begin
    Kinds:= Kinds + C.Kind + ' ';
    if C.Kind = 'impl-method' then Body:= C.Text;
  end;
  Assert.IsFalse(Kinds.Contains('stale-anchor'), 'X7: no stale-anchor chunk: ' + Kinds);
  Assert.IsTrue(Body.Contains('Writeln(''inc'')'), 'X7: the body of incImpl.inc: [' + Body + '] chunks: ' + Kinds);
end;

const
  SQL_PAIR = 'SELECT s.impl_start_line, COALESCE(f.path, ''<none>'') FROM symbols s LEFT JOIN files f ON f.id = s.impl_file_id ' +
             'WHERE s.qualified_name = ''uInc.IncProc'' AND s.kind = ''procedure''';

procedure TDLV169StoreIncQnameTest.X8_HostEditKeepsPair;
var
  Work, Db, Path: string;
begin
  IndexCopy(FDir, 'hostedit', Work, Db);
  Path:= TPath.Combine(Work, 'uInc.pas');
  TFile.AppendAllText(Path, '{ edited }'#13#10, TEncoding.ASCII);
  TFile.SetLastWriteTime(Path, Now + EDIT_SECS / SecsPerDay);
  IndexCopy(FDir, 'hostedit', Work, Db);
  var Store: ISymbolStore:= TSQLiteSymbolStore.Create(Db, True);
  Assert.AreEqual('1:incImpl.inc', V169Rows(Store, Work, SQL_PAIR), 'X8: pairing after a host-only edit');
end;

procedure TDLV169StoreIncQnameTest.X9_IncludeRenameUnpairs;
var
  Work, Db, Path: string;
begin
  IndexCopy(FDir, 'increname', Work, Db);
  Path:= TPath.Combine(Work, 'incImpl.inc');
  TFile.WriteAllText(Path, 'procedure IncProcRenamed;'#13#10'begin'#13#10'end;'#13#10, TEncoding.ASCII);
  TFile.SetLastWriteTime(Path, Now + EDIT_SECS / SecsPerDay);
  IndexCopy(FDir, 'increname', Work, Db);
  var Store: ISymbolStore:= TSQLiteSymbolStore.Create(Db, True);
  Assert.AreEqual('0:<none>', V169Rows(Store, Work, SQL_PAIR), 'X9: no stale pairing after the rename');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169StoreIncQnameTest);

end.
