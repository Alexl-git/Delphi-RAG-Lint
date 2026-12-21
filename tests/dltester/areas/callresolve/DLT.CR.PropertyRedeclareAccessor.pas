unit DLT.CR.PropertyRedeclareAccessor;

/// <summary>A property redeclared in a descendant (`property Val;`, `property Fld default 3;`, a partial
/// redeclaration, a dotted `read FRec.Sub` accessor) echoes the ancestor's accessors in member_accesses;
/// a full redeclaration shadows and an unresolvable ancestor leaves no accessor.</summary>
/// <remarks>Twin of tests\callresolve\run_property_redeclare_accessor.ps1. The old runner has 4 Check lines
/// executing 13 times (shape, 11 Acc cases, end-to-end); this twin makes 13 tests, one per executed check
/// (13 checks -> 13 tests). The embedded fixtures were extracted verbatim to
/// tests\callresolve\fixtures\prop-redeclare. Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_property_redeclare_accessor.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrPropertyRedeclareAccessorTest = class
  strict private
    FWork: string;
    FDb: string;
    FSites: TArray<string>;
    FMember: TArray<string>;
    FMode: TArray<string>;
    FAccessor: TArray<string>;
    function IndexOfSite(const pSite: string): Integer;
  public
    /// <summary>Indexes the fixture and reads the access map once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>shape: the access map is populated (&gt;= 8 sites).</summary>
    [Test] procedure AccessMapPopulated;
    /// <summary>The enclosing site's member access binds the member with the mode and accessor ('-' = no accessor).</summary>
    /// <param name="pSite">Enclosing routine name.</param>
    /// <param name="pMember">Expected bound member.</param>
    /// <param name="pMode">Expected access mode.</param>
    /// <param name="pAccessor">Expected accessor qualified name, '-' for none.</param>
    [Test]
    [TestCase('REDECLARED read echoes the ancestor getter', 'RedRead,uProp.TMid.Val,read,uProp.TBase.GetVal')]
    [TestCase('REDECLARED write echoes the ancestor setter', 'RedWrite,uProp.TMid.Val,write,uProp.TBase.SetVal')]
    [TestCase('REDECLARED two levels up', 'RedTwice,uProp.TLeaf.Val,read,uProp.TBase.GetVal')]
    [TestCase('REDECLARED a default clause, field accessor', 'RedField,uProp.TMid.Fld,read,uProp.TBase.FField')]
    [TestCase('REDECLARED an indexed property keeps its arity', 'RedIndex,uProp.TMid.Items,read,uProp.TBase.GetItem')]
    [TestCase('PARTIAL the read clause is inherited', 'PartRead,uProp.TMid.Part,read,uProp.TBase.FField')]
    [TestCase('DOTTED a read echoes the leftmost field', 'DotRead,uProp.TBase.Dot,read,uProp.TBase.FRec')]
    [TestCase('DOTTED a write echoes the leftmost field', 'DotWrite,uProp.TBase.Dot,write,uProp.TBase.FRec')]
    [TestCase('CONTROL the write clause is its own', 'PartWrite,uProp.TMid.Part,write,uProp.TBase.SetOther')]
    [TestCase('CONTROL a full redeclaration shadows', 'ShadowRead,uProp.TLeaf.Plain,read,uProp.TBase.FField')]
    [TestCase('CONTROL no ancestor declares it, no accessor', 'LostRead,uProp.TNoAnc.Lost,read,-')]
    procedure Accessor(const pSite, pMember, pMode, pAccessor: string);
    /// <summary>END TO END: find-callers GetVal lists the redeclared reads.</summary>
    [Test] procedure FindCallersListsRedeclaredReads;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.Engine,
  DLT.Json,
  DLT.WorkDir;

function TDLCrPropertyRedeclareAccessorTest.IndexOfSite(const pSite: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(FSites) do
    if FSites[I] = pSite then
      Result:= I;
end;

procedure TDLCrPropertyRedeclareAccessorTest.SetupFixture;
begin
  var Src: string;
  FWork:= TCR.Stage('proprede', ['prop-redeclare\uProp.pas', 'prop-redeclare\uUse.pas'], Src);
  FDb:= TPath.Combine(FWork, 'r.sqlite');
  TCR.Index(Src, FDb, FWork);
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT enc.name AS site, r.name_text AS member, ma.mode AS mode, m.qualified_name AS bound, ' +
    'ma.accessor_kind AS kind, a.qualified_name AS accessor FROM refs r JOIN symbols enc ON enc.id = r.enclosing_symbol_id ' +
    'LEFT JOIN member_accesses ma ON ma.ref_id = r.id LEFT JOIN symbols m ON m.id = ma.member_symbol_id ' +
    'LEFT JOIN symbols a ON a.id = ma.accessor_symbol_id WHERE r.kind = ''member-access''');
  for var I: Integer:= 0 to R.RowCount - 1 do
  begin
    FSites:= FSites + [R.Cell(I, 'site')];
    FMember:= FMember + [R.Cell(I, 'bound')];
    FMode:= FMode + [R.Cell(I, 'mode')];
    FAccessor:= FAccessor + [R.Cell(I, 'accessor')];
  end;
end;

procedure TDLCrPropertyRedeclareAccessorTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrPropertyRedeclareAccessorTest.AccessMapPopulated;
const
  MIN_SITES = 8;
begin
  Assert.IsTrue(Length(FSites) >= MIN_SITES, 'rows=' + IntToStr(Length(FSites)));
end;

procedure TDLCrPropertyRedeclareAccessorTest.Accessor(const pSite, pMember, pMode, pAccessor: string);
begin
  var I: Integer:= IndexOfSite(pSite);  // dl:ok index-possibly-out-of-range@c20e -- REVIEWED 2026-12-03 DTEST1a-3: index comes from a fixture table of known size; a miss fails the test
  Assert.IsTrue(I >= 0, 'no ref from ' + pSite);
  var Want: string:= if pAccessor = '-' then '' else pAccessor;
  Assert.IsTrue((FMember[I] = pMember) and (FMode[I] = pMode) and (FAccessor[I] = Want),
    'got member=' + FMember[I] + ' mode=' + FMode[I] + ' accessor=' + FAccessor[I]);
end;

procedure TDLCrPropertyRedeclareAccessorTest.FindCallersListsRedeclaredReads;
begin
  var C: string:= TDLEngine.Run(['query', 'find-callers', '--name', 'GetVal', '--resolved', '--db', FDb], FWork).Both;
  Assert.IsTrue(C.Contains('RedRead') and C.Contains('RedTwice'), C);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrPropertyRedeclareAccessorTest);

end.
