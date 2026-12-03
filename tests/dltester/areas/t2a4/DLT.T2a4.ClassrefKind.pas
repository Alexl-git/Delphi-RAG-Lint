unit DLT.T2a4.ClassrefKind;

/// <summary>Every `X = class of Y` declaration is symbols.kind = 'classref', signature 'class of Y', heritage 'Y',
/// with ONE ordinal-0 type_ancestors row naming Y; one-line `class(EBar)` declarations stay kind 'class'.</summary>
/// <remarks>Twin of tests\autotest\run_classref_kind.ps1 (13 checks -> 13 tests, same expectations; fixture
/// tests\fixtures\dispatch-forms is staged from the repo, never copied into the tests). Category t2a4.</remarks>

interface

uses
  DLT.Json,
  DUnitX.TestFramework;

type
  /// <summary>run_classref_kind.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a4')]
  TDLT2a4ClassrefKindTest = class
  strict private
    FWork: string;
    FDb: string;
    FIndexExit: Integer;
    FRefs: TDLSqlResult;
    function Row(const pQName, pColumn: string): string;
    function Ancestors(const pQName: string): TDLSqlResult;
    function KindOf(const pQName: string): string;
  public
    /// <summary>Stages and indexes the dispatch-forms fixture.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>Two TFormClass declarations are indexed.</summary>
    [Test] procedure TwoDeclarations;
    /// <summary>CR-UNIT: the unit-level declaration is kind classref.</summary>
    [Test] procedure UnitKind;
    /// <summary>CR-UNIT: signature 'class of TForm'.</summary>
    [Test] procedure UnitSignature;
    /// <summary>CR-UNIT: heritage 'TForm'.</summary>
    [Test] procedure UnitHeritage;
    /// <summary>CR-UNIT CR-ANC: one ordinal-0 ancestor TForm.</summary>
    [Test] procedure UnitAncestor;
    /// <summary>CR-NESTED: the nested declaration is kind classref.</summary>
    [Test] procedure NestedKind;
    /// <summary>CR-NESTED: signature 'class of TForm'.</summary>
    [Test] procedure NestedSignature;
    /// <summary>CR-NESTED: heritage 'TForm'.</summary>
    [Test] procedure NestedHeritage;
    /// <summary>CR-NESTED CR-ANC: one ordinal-0 ancestor TForm.</summary>
    [Test] procedure NestedAncestor;
    /// <summary>CR-NOCLASS: zero kind=class rows named TFormClass.</summary>
    [Test] procedure NoClassRows;
    /// <summary>NEG-EFoo (POSITIVE CONTROL): stays kind=class.</summary>
    [Test] procedure EFooStaysClass;
    /// <summary>NEG-EBar (POSITIVE CONTROL): stays kind=class.</summary>
    [Test] procedure EBarStaysClass;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.FX,
  DLT.WorkDir;

const
  UNIT_Q = 'DF.Main.TFormClass';
  NESTED_Q = 'DF.Main.TLauncher.TFormClass';

function TDLT2a4ClassrefKindTest.Row(const pQName, pColumn: string): string;
begin
  var V: TArray<string>:= TFX.Pick(FRefs, 'q', pQName, pColumn);
  Result:= if Length(V) = 1 then V[0] else Format('rows=%d', [Length(V)]);
end;

function TDLT2a4ClassrefKindTest.Ancestors(const pQName: string): TDLSqlResult;
begin
  var Ids: TArray<string>:= TFX.Pick(FRefs, 'q', pQName, 'id');
  Assert.IsTrue(Length(Ids) = 1, 'one declaration of ' + pQName);
  Result:= TFX.Sql(FDb, FWork, 'SELECT ordinal, ancestor_name AS an FROM type_ancestors WHERE symbol_id = ' + Ids[0]);
end;

function TDLT2a4ClassrefKindTest.KindOf(const pQName: string): string;
begin
  var R: TDLSqlResult:= TFX.Sql(FDb, FWork, 'SELECT kind FROM symbols WHERE qualified_name = ''' + pQName + '''');  // dl:ok sql-injection-concat@9b0c -- REVIEWED 2026-12-03 DTEST2a: pQName is a literal fixture name from the test, never user input
  Result:= if R.RowCount = 1 then R.Cell(0, 'kind') else Format('rows=%d', [R.RowCount]);
end;

procedure TDLT2a4ClassrefKindTest.SetupFixture;
var
  Src: string;
begin
  FWork:= TFX.Stage('classrefkind', ['tests\fixtures\dispatch-forms\DF.Base.pas', 'tests\fixtures\dispatch-forms\DF.FormA.dfm',
    'tests\fixtures\dispatch-forms\DF.FormA.pas', 'tests\fixtures\dispatch-forms\DF.FormC.dfm',
    'tests\fixtures\dispatch-forms\DF.FormC.pas', 'tests\fixtures\dispatch-forms\DF.FormD.dfm',
    'tests\fixtures\dispatch-forms\DF.FormD.pas', 'tests\fixtures\dispatch-forms\DF.Main.dfm',
    'tests\fixtures\dispatch-forms\DF.Main.pas', 'tests\fixtures\dispatch-forms\DF.Plans.pas',
    'tests\fixtures\dispatch-forms\DispatchForms.dpr', 'tests\fixtures\dispatch-forms\DispatchForms.dproj'], Src);
  FDb:= TPath.Combine(FWork, 'classref.sqlite');
  FIndexExit:= TFX.Index(Src, FDb, FWork).ExitCode;
  FRefs:= TFX.Sql(FDb, FWork, 'SELECT id, kind, qualified_name AS q, signature AS sig, heritage AS her FROM symbols ' +
    'WHERE name = ''TFormClass'' ORDER BY qualified_name');
end;

procedure TDLT2a4ClassrefKindTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a4ClassrefKindTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIndexExit, 'index exit code');
end;

procedure TDLT2a4ClassrefKindTest.TwoDeclarations;
begin
  Assert.AreEqual(2, FRefs.RowCount, 'rows');
end;

procedure TDLT2a4ClassrefKindTest.UnitKind;
begin
  Assert.AreEqual('classref', Row(UNIT_Q, 'kind'), 'kind of ' + UNIT_Q);
end;

procedure TDLT2a4ClassrefKindTest.UnitSignature;
begin
  Assert.AreEqual('class of TForm', Row(UNIT_Q, 'sig'), 'signature');
end;

procedure TDLT2a4ClassrefKindTest.UnitHeritage;
begin
  Assert.AreEqual('TForm', Row(UNIT_Q, 'her'), 'heritage');
end;

procedure TDLT2a4ClassrefKindTest.UnitAncestor;
begin
  var A: TDLSqlResult:= Ancestors(UNIT_Q);
  Assert.IsTrue((A.RowCount = 1) and (A.Cell(0, 'ordinal') = '0') and (A.Cell(0, 'an') = 'TForm'), Format('rows=%d', [A.RowCount]));
end;

procedure TDLT2a4ClassrefKindTest.NestedKind;
begin
  Assert.AreEqual('classref', Row(NESTED_Q, 'kind'), 'kind of ' + NESTED_Q);
end;

procedure TDLT2a4ClassrefKindTest.NestedSignature;
begin
  Assert.AreEqual('class of TForm', Row(NESTED_Q, 'sig'), 'signature');
end;

procedure TDLT2a4ClassrefKindTest.NestedHeritage;
begin
  Assert.AreEqual('TForm', Row(NESTED_Q, 'her'), 'heritage');
end;

procedure TDLT2a4ClassrefKindTest.NestedAncestor;
begin
  var A: TDLSqlResult:= Ancestors(NESTED_Q);
  Assert.IsTrue((A.RowCount = 1) and (A.Cell(0, 'ordinal') = '0') and (A.Cell(0, 'an') = 'TForm'), Format('rows=%d', [A.RowCount]));
end;

procedure TDLT2a4ClassrefKindTest.NoClassRows;
begin
  var R: TDLSqlResult:= TFX.Sql(FDb, FWork, 'SELECT id FROM symbols WHERE name = ''TFormClass'' AND kind = ''class''');
  Assert.AreEqual(0, R.RowCount, 'kind=class rows named TFormClass');
end;

procedure TDLT2a4ClassrefKindTest.EFooStaysClass;
begin
  Assert.AreEqual('class', KindOf('DF.Base.EFoo'), 'kind');
end;

procedure TDLT2a4ClassrefKindTest.EBarStaysClass;
begin
  Assert.AreEqual('class', KindOf('DF.Base.EBar'), 'kind');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a4ClassrefKindTest);

end.
