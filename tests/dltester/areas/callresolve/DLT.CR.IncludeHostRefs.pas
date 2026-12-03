unit DLT.CR.IncludeHostRefs;

/// <summary>Refs written inside an include file resolve through the HOST unit that includes it:
/// a single host binds its types, routines, fields and used units; two hosts that agree bind,
/// two that disagree and an include with no host stay unbound (controls).</summary>
/// <remarks>Twin of tests\callresolve\run_include_host_refs.ps1 (20 checks -> 20 tests, same
/// expectations; fixtures fixtures\include_host_refs\*). Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json;

type
  /// <summary>run_include_host_refs.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrIncludeHostRefsTest = class
  strict private
    FWork: string;
    FDb: string;
    FRows: TDLSqlResult;
    function Target(const pSrc: string; pLine: Integer; const pName, pKind: string): string;
    procedure Expect(const pSrc: string; pLine: Integer; const pName, pKind, pWant: string);
  public
    /// <summary>Indexes the include fixtures and reads every ref written in a .inc once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The includes produced refs (at least 25).</summary>
    [Test] procedure IncludesProducedRefs;
    /// <summary>Single host: THost (method header qualifier).</summary>
    [Test] procedure HostTypeQualifier;
    /// <summary>Single host: THidden (local var type, implementation record of the host).</summary>
    [Test] procedure HiddenLocalType;
    /// <summary>Single host: Helper (Self method call).</summary>
    [Test] procedure SelfMethodCall;
    /// <summary>Single host: HostProc (host routine).</summary>
    [Test] procedure HostRoutineCall;
    /// <summary>Single host: gHost (write).</summary>
    [Test] procedure HostGlobalWrite;
    /// <summary>Single host: cHost (read).</summary>
    [Test] procedure HostConstRead;
    /// <summary>Single host: HostFn (parenless call).</summary>
    [Test] procedure HostFnParenless;
    /// <summary>Single host: cUsed (const of a unit the host uses).</summary>
    [Test] procedure UsedUnitConst;
    /// <summary>Single host: R (local of the include method body).</summary>
    [Test] procedure IncludeLocalRead;
    /// <summary>Single host: UProc (routine of a unit the host uses).</summary>
    [Test] procedure UsedUnitRoutine;
    /// <summary>Single host: THost (var type in a free routine).</summary>
    [Test] procedure HostTypeInFreeRoutine;
    /// <summary>Single host: THost (THost.Create receiver).</summary>
    [Test] procedure HostCreateReceiver;
    /// <summary>Single host: HostProc has its call edge.</summary>
    [Test] procedure HostProcHasCallEdge;
    /// <summary>The include method body THost.Run is a symbol (lines 1-10).</summary>
    [Test] procedure IncludeMethodBodyIsSymbol;
    /// <summary>Two hosts agree: UProc binds.</summary>
    [Test] procedure TwoHostsAgree;
    /// <summary>Control, two hosts disagree: Emit (each host has its own) stays unbound.</summary>
    [Test] procedure TwoHostsDisagreeEmit;
    /// <summary>Control, two hosts disagree: Clash (MA own, MB from IncHostU) stays unbound.</summary>
    [Test] procedure TwoHostsDisagreeClash;
    /// <summary>Control, no host: HostProc stays unbound.</summary>
    [Test] procedure NoHostHostProc;
    /// <summary>Control, no host: UProc stays unbound.</summary>
    [Test] procedure NoHostUProc;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.Engine,
  DLT.WorkDir;

procedure TDLCrIncludeHostRefsTest.SetupFixture;
begin
  var Src: string;
  FWork:= TCR.Stage('inchost', ['include_host_refs\IncHostH.pas', 'include_host_refs\IncHostH_impl.inc',
    'include_host_refs\IncHostMA.pas', 'include_host_refs\IncHostMB.pas', 'include_host_refs\IncHostProj.dpr',
    'include_host_refs\IncHostShared.inc', 'include_host_refs\IncHostStray.inc', 'include_host_refs\IncHostU.pas'], Src);
  FDb:= TPath.Combine(FWork, 'inchost.sqlite');
  TCR.Index(Src, FDb, FWork);
  FRows:= TCR.Sql(FDb, FWork,
    'SELECT f.path AS src, r.name_text AS name, r.kind AS kind, r.start_line AS line, ' +
    'COALESCE(tf.path, '''') AS target, COALESCE(s.start_line, 0) AS tline, ' +
    '(SELECT COUNT(*) FROM call_edges c WHERE c.ref_id = r.id AND c.target_symbol_id = r.symbol_id) AS edges ' +
    'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id LEFT JOIN files tf ON tf.id = s.file_id ' +
    'WHERE f.path LIKE ''%.inc''');
end;

procedure TDLCrIncludeHostRefsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLCrIncludeHostRefsTest.Target(const pSrc: string; pLine: Integer; const pName, pKind: string): string;
begin
  var Hit: Integer:= -1;
  var N: Integer:= 0;
  for var I: Integer:= 0 to FRows.RowCount - 1 do
    if SameText(TPath.GetFileName(FRows.Cell(I, 'src')), pSrc) and (FRows.Cell(I, 'line') = IntToStr(pLine))
       and (FRows.Cell(I, 'name') = pName) and (FRows.Cell(I, 'kind') = pKind) then
    begin
      Inc(N);
      Hit:= I;
    end;
  if N <> 1 then
    Exit('<' + IntToStr(N) + ' refs>');
  if FRows.Cell(Hit, 'target') = '' then
    Exit('');
  Result:= TPath.GetFileName(FRows.Cell(Hit, 'target')) + ':' + FRows.Cell(Hit, 'tline');
end;

procedure TDLCrIncludeHostRefsTest.Expect(const pSrc: string; pLine: Integer; const pName, pKind, pWant: string);
begin
  Assert.AreEqual(pWant, Target(pSrc, pLine, pName, pKind), pName + ' at ' + pSrc + ':' + IntToStr(pLine));
end;

procedure TDLCrIncludeHostRefsTest.IncludesProducedRefs;
begin
  Assert.IsTrue(FRows.RowCount >= 25, 'refs: ' + IntToStr(FRows.RowCount));  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST1a: minimum ref count from the old runner check
end;

procedure TDLCrIncludeHostRefsTest.HostTypeQualifier;
begin
  Expect('IncHostH_impl.inc', 1, 'THost', 'type_use', 'IncHostH.pas:9');
end;

procedure TDLCrIncludeHostRefsTest.HiddenLocalType;
begin
  Expect('IncHostH_impl.inc', 3, 'THidden', 'type_use', 'IncHostH.pas:27');  // dl:ok large-magic-number -- REVIEWED 2026-12-03 DTEST1a: expected fixture source line number
end;

procedure TDLCrIncludeHostRefsTest.SelfMethodCall;
begin
  Expect('IncHostH_impl.inc', 5, 'Helper', 'call', 'IncHostH.pas:12');
end;

procedure TDLCrIncludeHostRefsTest.HostRoutineCall;
begin
  Expect('IncHostH_impl.inc', 6, 'HostProc', 'call', 'IncHostH.pas:21');  // dl:ok large-magic-number -- REVIEWED 2026-12-03 DTEST1a: expected fixture source line number
end;

procedure TDLCrIncludeHostRefsTest.HostGlobalWrite;
begin
  Expect('IncHostH_impl.inc', 7, 'gHost', 'write', 'IncHostH.pas:19');  // dl:ok large-magic-number -- REVIEWED 2026-12-03 DTEST1a: expected fixture source line number
end;

procedure TDLCrIncludeHostRefsTest.HostConstRead;
begin
  Expect('IncHostH_impl.inc', 7, 'cHost', 'read', 'IncHostH.pas:16');  // dl:ok large-magic-number -- REVIEWED 2026-12-03 DTEST1a: expected fixture source line number
end;

procedure TDLCrIncludeHostRefsTest.HostFnParenless;
begin
  Expect('IncHostH_impl.inc', 7, 'HostFn', 'read', 'IncHostH.pas:22');  // dl:ok large-magic-number -- REVIEWED 2026-12-03 DTEST1a: expected fixture source line number
end;

procedure TDLCrIncludeHostRefsTest.UsedUnitConst;
begin
  Expect('IncHostH_impl.inc', 7, 'cUsed', 'read', 'IncHostU.pas:9');
end;

procedure TDLCrIncludeHostRefsTest.IncludeLocalRead;
begin
  Expect('IncHostH_impl.inc', 8, 'R', 'read', 'IncHostH_impl.inc:3');
end;

procedure TDLCrIncludeHostRefsTest.UsedUnitRoutine;
begin
  Expect('IncHostH_impl.inc', 9, 'UProc', 'call', 'IncHostU.pas:5');
end;

procedure TDLCrIncludeHostRefsTest.HostTypeInFreeRoutine;
begin
  Expect('IncHostH_impl.inc', 14, 'THost', 'type_use', 'IncHostH.pas:9');  // dl:ok large-magic-number -- REVIEWED 2026-12-03 DTEST1a: expected fixture source line number
end;

procedure TDLCrIncludeHostRefsTest.HostCreateReceiver;
begin
  Expect('IncHostH_impl.inc', 16, 'THost', 'read', 'IncHostH.pas:9');  // dl:ok large-magic-number -- REVIEWED 2026-12-03 DTEST1a: expected fixture source line number
end;

procedure TDLCrIncludeHostRefsTest.HostProcHasCallEdge;
begin
  var N: Integer:= 0;
  var Edges: string:= '';
  for var I: Integer:= 0 to FRows.RowCount - 1 do
    if SameText(TPath.GetFileName(FRows.Cell(I, 'src')), 'IncHostH_impl.inc') and (FRows.Cell(I, 'line') = '6')
       and (FRows.Cell(I, 'name') = 'HostProc') and (FRows.Cell(I, 'kind') = 'call') then
    begin
      Inc(N);
      Edges:= FRows.Cell(I, 'edges');
    end;
  Assert.IsTrue((N = 1) and (Edges = '1'), 'refs=' + IntToStr(N) + ' edges=' + Edges);
end;

procedure TDLCrIncludeHostRefsTest.IncludeMethodBodyIsSymbol;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT s.kind AS kind, s.impl_start_line AS a, s.impl_end_line AS b FROM symbols s JOIN files f ON f.id = s.file_id ' +
    'WHERE f.path LIKE ''%IncHostH_impl.inc'' AND s.qualified_name = ''THost.Run''');
  Assert.AreEqual(1, R.RowCount, 'rows');
  Assert.AreEqual('method', R.Cell(0, 'kind'), 'kind');
  Assert.AreEqual('1', R.Cell(0, 'a'), 'impl_start_line');
  Assert.AreEqual('10', R.Cell(0, 'b'), 'impl_end_line');
end;

procedure TDLCrIncludeHostRefsTest.TwoHostsAgree;
begin
  Expect('IncHostShared.inc', 4, 'UProc', 'call', 'IncHostU.pas:5');
end;

procedure TDLCrIncludeHostRefsTest.TwoHostsDisagreeEmit;
begin
  Expect('IncHostShared.inc', 3, 'Emit', 'call', '');
end;

procedure TDLCrIncludeHostRefsTest.TwoHostsDisagreeClash;
begin
  Expect('IncHostShared.inc', 5, 'Clash', 'call', '');
end;

procedure TDLCrIncludeHostRefsTest.NoHostHostProc;
begin
  Expect('IncHostStray.inc', 3, 'HostProc', 'call', '');
end;

procedure TDLCrIncludeHostRefsTest.NoHostUProc;
begin
  Expect('IncHostStray.inc', 4, 'UProc', 'call', '');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrIncludeHostRefsTest);

end.
