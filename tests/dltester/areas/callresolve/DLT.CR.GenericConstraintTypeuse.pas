unit DLT.CR.GenericConstraintTypeuse;

/// <summary>A generic constraint (TBox&lt;I: IMicX&gt;) is not a parameter NAME: the heritage
/// type_use of the constraint binds, while real parameter names (TItem) stay unbound.</summary>
/// <remarks>Twin of tests\callresolve\run_generic_constraint_typeuse.ps1 (5 checks -> 5 tests,
/// same expectations, controls G2/C1/C2 included). Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_generic_constraint_typeuse.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrGenericConstraintTypeuseTest = class
  strict private
    FWork: string;
    FDb: string;
    function Bound(pLine: Integer; const pName: string; pMinCol: Integer = 0): string;
  public
    /// <summary>Indexes tests\fixtures\rba-generic-constraint-typeuse into a scratch DB.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>G2 CONTROL plain-class heritage IMicX bound.</summary>
    [Test] procedure G2PlainHeritageBound;
    /// <summary>G1 generic-class heritage IMicX bound to the same symbol as G2.</summary>
    [Test] procedure G1GenericHeritageBound;
    /// <summary>G3 line 20 carries exactly the constraint + heritage IMicX refs.</summary>
    [Test] procedure G3TwoRefsOnLine20;
    /// <summary>C1 CONTROL TItem in TBox&lt;TItem: IMicX&gt; stays a parameter (unbound).</summary>
    [Test] procedure C1ParameterStaysUnbound;
    /// <summary>C2 CONTROL implementation header TItem stays a parameter (unbound).</summary>
    [Test] procedure C2HeaderParameterStaysUnbound;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.CR,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

function TDLCrGenericConstraintTypeuseTest.Bound(pLine: Integer; const pName: string; pMinCol: Integer): string;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT COALESCE(r.symbol_id,''-'') AS sid FROM refs r JOIN files f ON f.id=r.file_id ' +
    'WHERE f.path LIKE ''%\uMicXBase.pas'' AND r.start_line=' + IntToStr(pLine) +
    ' AND r.name_text=''' + pName + ''' AND r.kind=''type_use'' AND r.start_col>=' + IntToStr(pMinCol));
  if R.RowCount <> 1 then
    Exit('<' + IntToStr(R.RowCount) + ' refs>');
  Result:= R.Cell(0, 'sid');
end;

procedure TDLCrGenericConstraintTypeuseTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('gencons');
  FDb:= TPath.Combine(FWork, 'gencons.sqlite');
  Assert.AreEqual(0, TCR.Index(TDLPaths.Repo('tests\fixtures\rba-generic-constraint-typeuse'), FDb, FWork).ExitCode, 'index exit');
end;

procedure TDLCrGenericConstraintTypeuseTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrGenericConstraintTypeuseTest.G2PlainHeritageBound;
begin
  var G2: string:= Bound(23, 'IMicX');  // dl:ok large-magic-number@7842 -- REVIEWED 2026-12-03 DTEST1a: expected fixture source line number
  Assert.IsTrue(TRegEx.IsMatch(G2, '^\d+$'), 'symbol=' + G2);
end;

procedure TDLCrGenericConstraintTypeuseTest.G1GenericHeritageBound;
begin
  var G2: string:= Bound(23, 'IMicX');  // dl:ok large-magic-number@7842 -- REVIEWED 2026-12-03 DTEST1a: expected fixture source line number
  var G1: string:= Bound(20, 'IMicX', 30);
  Assert.IsTrue(TRegEx.IsMatch(G1, '^\d+$') and (G1 = G2), 'symbol=' + G1 + ' control=' + G2);
end;

procedure TDLCrGenericConstraintTypeuseTest.G3TwoRefsOnLine20;
begin
  var G3: string:= Bound(20, 'IMicX');
  Assert.AreEqual('<2 refs>', G3, 'got');
end;

procedure TDLCrGenericConstraintTypeuseTest.C1ParameterStaysUnbound;
begin
  var C1: string:= Bound(27, 'TItem');  // dl:ok large-magic-number@eff3 -- REVIEWED 2026-12-03 DTEST1a: expected fixture source line number
  Assert.AreEqual('-', C1, 'symbol');
end;

procedure TDLCrGenericConstraintTypeuseTest.C2HeaderParameterStaysUnbound;
begin
  var C2: string:= Bound(32, 'TItem');
  Assert.AreEqual('-', C2, 'symbol');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrGenericConstraintTypeuseTest);

end.
