unit DLT.CR.IncludeDeclBind;

/// <summary>Declarations that live in an INCLUDE file (interface and implementation includes, a routine
/// after a type section) bind from the units that use the host; units that do not use it, and users of
/// an implementation-section include, stay unbound.</summary>
/// <remarks>Twin of tests\callresolve\run_include_decl_bind.ps1 (24 checks -> 24 tests, same
/// expectations; one query of the 23 candidate refs, as in the runner). Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json;

type
  /// <summary>run_include_decl_bind.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrIncludeDeclBindTest = class
  strict private
    FWork: string;
    FDb: string;
    FRows: TDLSqlResult;
    function Target(const pSrc, pName, pKind: string): string;
    function EdgeCount(const pSrc, pName, pKind: string): string;
  public
    /// <summary>Stages and indexes the fixture and reads the candidate refs once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>the fixture produced the 23 candidate refs.</summary>
    [Test] procedure CandidateRefCount;
    /// <summary>B: TFoo (type_use) binds to the include declaration.</summary>
    [Test] procedure BTypeUseBinds;
    /// <summary>B: TFoo (read) binds to the include declaration.</summary>
    [Test] procedure BReadBinds;
    /// <summary>B: P (call) binds to the include declaration.</summary>
    [Test] procedure BCallBinds;
    /// <summary>B: P has a call edge to the include declaration.</summary>
    [Test] procedure BCallHasEdge;
    /// <summary>B: cIncLimit (read) binds to the include declaration.</summary>
    [Test] procedure BConstBinds;
    /// <summary>A: TFoo in the host binds to the include declaration.</summary>
    [Test] procedure AHostTypeUseBinds;
    /// <summary>control: TBar (type_use) still binds to IncDeclA.pas.</summary>
    [Test] procedure ControlTBarTypeUse;
    /// <summary>control: TBar (read) still binds to IncDeclA.pas.</summary>
    [Test] procedure ControlTBarRead;
    /// <summary>control: Q (call) still binds to IncDeclA.pas.</summary>
    [Test] procedure ControlQCall;
    /// <summary>control: cImplOnly (an implementation include) stays unbound from B.</summary>
    [Test] procedure ControlImplOnlyUnbound;
    /// <summary>control: C (no uses) does not bind TFoo.</summary>
    [Test] procedure ControlCTFooUnbound;
    /// <summary>control: C (no uses) does not bind P.</summary>
    [Test] procedure ControlCPUnbound;
    /// <summary>control: C (no uses) does not bind cIncLimit.</summary>
    [Test] procedure ControlCConstUnbound;
    /// <summary>(a) IncDeclD_decls.inc declares R (a routine after a type section), line 5.</summary>
    [Test] procedure RoutineAfterTypeSectionDeclared;
    /// <summary>(a) E: R (call) binds to the include declaration.</summary>
    [Test] procedure ERCallBinds;
    /// <summary>(a) control: E: TBaz (type_use) binds to the include declaration.</summary>
    [Test] procedure ETBazBinds;
    /// <summary>(a) control: F (no uses) does not bind R.</summary>
    [Test] procedure FRUnbound;
    /// <summary>(b) D: cImplD (read) binds to its implementation include.</summary>
    [Test] procedure DImplConstBinds;
    /// <summary>(b) D: THiddenD (type_use) binds to its implementation include.</summary>
    [Test] procedure DImplTypeBinds;
    /// <summary>(b) D: ImplR (call) binds to its implementation include.</summary>
    [Test] procedure DImplCallBinds;
    /// <summary>(b) control: E (uses D) does not see cImplD.</summary>
    [Test] procedure EDoesNotSeeImplConst;
    /// <summary>(b) control: E (uses D) does not see THiddenD.</summary>
    [Test] procedure EDoesNotSeeImplType;
    /// <summary>(b) control: E (uses D) does not see ImplR.</summary>
    [Test] procedure EDoesNotSeeImplCall;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.CR.G1,
  DLT.WorkDir;

const
  EXPECTED_REFS = 23;

function TDLCrIncludeDeclBindTest.Target(const pSrc, pName, pKind: string): string;
begin
  var Hit: Integer:= -1;
  var N: Integer:= 0;
  for var I: Integer:= 0 to FRows.RowCount - 1 do
    if (TPath.GetFileName(FRows.Cell(I, 'src')) = pSrc) and (FRows.Cell(I, 'name') = pName) and (FRows.Cell(I, 'kind') = pKind) then  // dl:ok filename-compare-case@8f98 -- REVIEWED 2026-12-03 DTEST1a-3: fixture file names are produced by the test in one case
    begin
      Inc(N);
      Hit:= I;
    end;
  if N <> 1 then
    Exit('<' + N.ToString + ' refs>');
  Result:= TPath.GetFileName(FRows.Cell(Hit, 'target'));
end;

function TDLCrIncludeDeclBindTest.EdgeCount(const pSrc, pName, pKind: string): string;
begin
  Result:= '<none>';
  for var I: Integer:= 0 to FRows.RowCount - 1 do
    if (TPath.GetFileName(FRows.Cell(I, 'src')) = pSrc) and (FRows.Cell(I, 'name') = pName) and (FRows.Cell(I, 'kind') = pKind) then  // dl:ok filename-compare-case@8f98 -- REVIEWED 2026-12-03 DTEST1a-3: fixture file names are produced by the test in one case
      Result:= FRows.Cell(I, 'edges');
end;

procedure TDLCrIncludeDeclBindTest.SetupFixture;
begin
  var Src: string;
  FWork:= TG1.StageFolder('incdecl', 'include_decl_bind', Src);
  FDb:= TPath.Combine(FWork, 'incdecl.sqlite');
  TCR.Index(Src, FDb, FWork);
  FRows:= TCR.Sql(FDb, FWork,
    'SELECT f.path AS src, r.name_text AS name, r.kind AS kind, r.start_line AS line, ' +
    'COALESCE(tf.path, '''') AS target, (SELECT COUNT(*) FROM call_edges c WHERE c.ref_id = r.id AND c.target_symbol_id = r.symbol_id) AS edges ' +
    'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id LEFT JOIN files tf ON tf.id = s.file_id ' +
    'WHERE r.name_text IN (''TFoo'', ''P'', ''cIncLimit'', ''cImplOnly'', ''TBar'', ''Q'', ''R'', ''TBaz'', ''cImplD'', ''THiddenD'', ''ImplR'') ' +
    'AND r.kind IN (''type_use'', ''read'', ''call'')');
end;

procedure TDLCrIncludeDeclBindTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrIncludeDeclBindTest.CandidateRefCount;
begin
  Assert.IsTrue(FRows.RowCount = EXPECTED_REFS, 'rows=' + FRows.RowCount.ToString);
end;

procedure TDLCrIncludeDeclBindTest.BTypeUseBinds;
begin
  Assert.AreEqual('IncDeclA_decls.inc', Target('IncDeclB.pas', 'TFoo', 'type_use'));
end;

procedure TDLCrIncludeDeclBindTest.BReadBinds;
begin
  Assert.AreEqual('IncDeclA_decls.inc', Target('IncDeclB.pas', 'TFoo', 'read'));
end;

procedure TDLCrIncludeDeclBindTest.BCallBinds;
begin
  Assert.AreEqual('IncDeclA_decls.inc', Target('IncDeclB.pas', 'P', 'call'));
end;

procedure TDLCrIncludeDeclBindTest.BCallHasEdge;
begin
  Assert.AreEqual('1', EdgeCount('IncDeclB.pas', 'P', 'call'));
end;

procedure TDLCrIncludeDeclBindTest.BConstBinds;
begin
  Assert.AreEqual('IncDeclA_decls.inc', Target('IncDeclB.pas', 'cIncLimit', 'read'));
end;

procedure TDLCrIncludeDeclBindTest.AHostTypeUseBinds;
begin
  Assert.AreEqual('IncDeclA_decls.inc', Target('IncDeclA.pas', 'TFoo', 'type_use'));
end;

procedure TDLCrIncludeDeclBindTest.ControlTBarTypeUse;
begin
  Assert.AreEqual('IncDeclA.pas', Target('IncDeclB.pas', 'TBar', 'type_use'));
end;

procedure TDLCrIncludeDeclBindTest.ControlTBarRead;
begin
  Assert.AreEqual('IncDeclA.pas', Target('IncDeclB.pas', 'TBar', 'read'));
end;

procedure TDLCrIncludeDeclBindTest.ControlQCall;
begin
  Assert.AreEqual('IncDeclA.pas', Target('IncDeclB.pas', 'Q', 'call'));
end;

procedure TDLCrIncludeDeclBindTest.ControlImplOnlyUnbound;
begin
  Assert.AreEqual('', Target('IncDeclB.pas', 'cImplOnly', 'read'));
end;

procedure TDLCrIncludeDeclBindTest.ControlCTFooUnbound;
begin
  Assert.AreEqual('', Target('IncDeclC.pas', 'TFoo', 'type_use'));
end;

procedure TDLCrIncludeDeclBindTest.ControlCPUnbound;
begin
  Assert.AreEqual('', Target('IncDeclC.pas', 'P', 'call'));
end;

procedure TDLCrIncludeDeclBindTest.ControlCConstUnbound;
begin
  Assert.AreEqual('', Target('IncDeclC.pas', 'cIncLimit', 'read'));
end;

procedure TDLCrIncludeDeclBindTest.RoutineAfterTypeSectionDeclared;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT s.kind AS kind, s.start_line AS line FROM symbols s JOIN files f ON f.id = s.file_id ' +
    'WHERE s.name = ''R'' AND f.path LIKE ''%IncDeclD_decls.inc''');
  Assert.IsTrue((R.RowCount = 1) and (R.Cell(0, 'kind') = 'procedure') and (R.Cell(0, 'line') = '5'), 'rows=' + R.RowCount.ToString);
end;

procedure TDLCrIncludeDeclBindTest.ERCallBinds;
begin
  Assert.AreEqual('IncDeclD_decls.inc', Target('IncDeclE.pas', 'R', 'call'));
end;

procedure TDLCrIncludeDeclBindTest.ETBazBinds;
begin
  Assert.AreEqual('IncDeclD_decls.inc', Target('IncDeclE.pas', 'TBaz', 'type_use'));
end;

procedure TDLCrIncludeDeclBindTest.FRUnbound;
begin
  Assert.AreEqual('', Target('IncDeclF.pas', 'R', 'call'));
end;

procedure TDLCrIncludeDeclBindTest.DImplConstBinds;
begin
  Assert.AreEqual('IncDeclD_impl.inc', Target('IncDeclD.pas', 'cImplD', 'read'));
end;

procedure TDLCrIncludeDeclBindTest.DImplTypeBinds;
begin
  Assert.AreEqual('IncDeclD_impl.inc', Target('IncDeclD.pas', 'THiddenD', 'type_use'));
end;

procedure TDLCrIncludeDeclBindTest.DImplCallBinds;
begin
  Assert.AreEqual('IncDeclD_impl.inc', Target('IncDeclD.pas', 'ImplR', 'call'));
end;

procedure TDLCrIncludeDeclBindTest.EDoesNotSeeImplConst;
begin
  Assert.AreEqual('', Target('IncDeclE.pas', 'cImplD', 'read'));
end;

procedure TDLCrIncludeDeclBindTest.EDoesNotSeeImplType;
begin
  Assert.AreEqual('', Target('IncDeclE.pas', 'THiddenD', 'type_use'));
end;

procedure TDLCrIncludeDeclBindTest.EDoesNotSeeImplCall;
begin
  Assert.AreEqual('', Target('IncDeclE.pas', 'ImplR', 'call'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrIncludeDeclBindTest);

end.
