unit DLT.T2a4.ClassrefTypeUse;

/// <summary>A `type_use` ref that names a `class of X` declaration (kind classref) binds to that classref symbol,
/// same-unit and cross-unit; `C.Create` / `ItemClasses[I].Create` bind to the class constructor with a call edge.</summary>
/// <remarks>Twin of tests\autotest\run_classref_type_use.ps1 (9 checks -> 9 tests, same expectations; fixture
/// tests\fixtures\classref-type-use). Category t2a4.</remarks>

interface

uses
  DLT.Json,
  DUnitX.TestFramework;

type
  /// <summary>run_classref_type_use.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a4')]
  TDLT2a4ClassrefTypeUseTest = class
  strict private
    FWork: string;
    FDb: string;
    FIndexExit: Integer;
    function RefsOf(const pKind, pName: string): TDLSqlResult;
    function Bound(const pRes: TDLSqlResult; const pQName, pKind: string): Integer;
    function CtorAt(const pLine: Integer; out pQName: string; out pEdges: string): Boolean;
  public
    /// <summary>Stages and indexes the fixture.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>TU-CROSS: 3 type_use refs of TItemClass.</summary>
    [Test] procedure CrossThreeRefs;
    /// <summary>TU-CROSS: all bind to CrBase.TItemClass (classref).</summary>
    [Test] procedure CrossAllBound;
    /// <summary>TU-LOCAL: TLocalClass binds to CrUser.TLocalClass.</summary>
    [Test] procedure LocalBound;
    /// <summary>NEG-SCOPE: TOtherClass (unit not used) stays unresolved.</summary>
    [Test] procedure OutOfScopeStaysNull;
    /// <summary>POS-CLASS: TItemA type_use binds to CrBase.TItemA (positive control).</summary>
    [Test] procedure PlainClassBound;
    /// <summary>POS-CTOR: TItemA.Create binds with an edge (positive control).</summary>
    [Test] procedure CtorPositiveControl;
    /// <summary>CTOR-VAR: C.Create (C: TItemClass) binds to TItemA.Create.</summary>
    [Test] procedure CtorViaVariable;
    /// <summary>CTOR-IDX: ItemClasses[I].Create binds to TItemA.Create.</summary>
    [Test] procedure CtorViaArrayIndex;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.FX,
  DLT.WorkDir;

const
  LINE_POS_CTOR = 33;  // CrUser.pas: A := TItemA.Create;
  LINE_CTOR_VAR = 35;  // CrUser.pas: A := C.Create;
  LINE_CTOR_IDX = 39;  // CrUser.pas: A := ItemClasses[I].Create;

function TDLT2a4ClassrefTypeUseTest.RefsOf(const pKind, pName: string): TDLSqlResult;
begin
  Result:= TFX.Sql(FDb, FWork, 'SELECT r.id, r.start_line AS ln, r.symbol_id AS sid, s.kind AS sk, s.qualified_name AS q ' +
    'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id ' +
    'WHERE f.path LIKE ''%CrUser.pas'' AND r.kind = ''' + pKind + ''' AND r.name_text = ''' + pName + ''' ORDER BY r.start_line');
end;

function TDLT2a4ClassrefTypeUseTest.Bound(const pRes: TDLSqlResult; const pQName, pKind: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to pRes.RowCount - 1 do
    if (pRes.Cell(I, 'q') = pQName) and (pRes.Cell(I, 'sk') = pKind) then
      Inc(Result);
end;

function TDLT2a4ClassrefTypeUseTest.CtorAt(const pLine: Integer; out pQName: string; out pEdges: string): Boolean;
begin
  var R: TDLSqlResult:= TFX.Sql(FDb, FWork, 'SELECT r.start_line AS ln, s.qualified_name AS q, ' +
    '(SELECT count(*) FROM call_edges e WHERE e.ref_id = r.id AND e.target_symbol_id = r.symbol_id) AS ne ' +
    'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id ' +
    'WHERE f.path LIKE ''%CrUser.pas'' AND r.kind = ''member-access'' AND r.name_text = ''Create'' ORDER BY r.start_line');
  Result:= False;
  pQName:= '';
  pEdges:= '';
  for var I: Integer:= 0 to R.RowCount - 1 do
    if R.Cell(I, 'ln') = IntToStr(pLine) then
    begin
      pQName:= R.Cell(I, 'q');
      pEdges:= R.Cell(I, 'ne');
      Exit(True);
    end;
end;

procedure TDLT2a4ClassrefTypeUseTest.SetupFixture;
var
  Src: string;
begin
  FWork:= TFX.Stage('classreftu', ['tests\fixtures\classref-type-use\CrBase.pas', 'tests\fixtures\classref-type-use\CrOther.pas',
    'tests\fixtures\classref-type-use\CrUser.pas'], Src);
  FDb:= TPath.Combine(FWork, 'classref_tu.sqlite');
  FIndexExit:= TFX.Index(Src, FDb, FWork).ExitCode;
end;

procedure TDLT2a4ClassrefTypeUseTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a4ClassrefTypeUseTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIndexExit, 'index exit code');
end;

procedure TDLT2a4ClassrefTypeUseTest.CrossThreeRefs;
begin
  Assert.AreEqual(3, RefsOf('type_use', 'TItemClass').RowCount, 'rows');
end;

procedure TDLT2a4ClassrefTypeUseTest.CrossAllBound;
begin
  Assert.AreEqual(3, Bound(RefsOf('type_use', 'TItemClass'), 'CrBase.TItemClass', 'classref'), 'bound to CrBase.TItemClass');
end;

procedure TDLT2a4ClassrefTypeUseTest.LocalBound;
begin
  var L: TDLSqlResult:= RefsOf('type_use', 'TLocalClass');
  Assert.IsTrue((L.RowCount = 1) and (Bound(L, 'CrUser.TLocalClass', 'classref') = 1), Format('rows=%d', [L.RowCount]));
end;

procedure TDLT2a4ClassrefTypeUseTest.OutOfScopeStaysNull;
begin
  var N: TDLSqlResult:= RefsOf('type_use', 'TOtherClass');
  Assert.IsTrue((N.RowCount = 1) and (N.Cell(0, 'sid') = ''), Format('rows=%d', [N.RowCount]));
end;

procedure TDLT2a4ClassrefTypeUseTest.PlainClassBound;
begin
  var P: TDLSqlResult:= RefsOf('type_use', 'TItemA');
  Assert.IsTrue((P.RowCount >= 1) and (Bound(P, 'CrBase.TItemA', 'class') = P.RowCount), Format('rows=%d', [P.RowCount]));
end;

procedure TDLT2a4ClassrefTypeUseTest.CtorPositiveControl;
var
  Q, Ne: string;
begin
  Assert.IsTrue(CtorAt(LINE_POS_CTOR, Q, Ne) and (Q = 'CrBase.TItemA.Create') and (Ne = '1'), Format('q=%s edges=%s', [Q, Ne]));
end;

procedure TDLT2a4ClassrefTypeUseTest.CtorViaVariable;
var
  Q, Ne: string;
begin
  Assert.IsTrue(CtorAt(LINE_CTOR_VAR, Q, Ne) and (Q = 'CrBase.TItemA.Create') and (Ne = '1'), Format('q=%s edges=%s', [Q, Ne]));
end;

procedure TDLT2a4ClassrefTypeUseTest.CtorViaArrayIndex;
var
  Q, Ne: string;
begin
  Assert.IsTrue(CtorAt(LINE_CTOR_IDX, Q, Ne) and (Q = 'CrBase.TItemA.Create') and (Ne = '1'), Format('q=%s edges=%s', [Q, Ne]));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a4ClassrefTypeUseTest);

end.
