unit DLT.CR.OverloadArgshape;

/// <summary>The SHAPE of an argument (a literal, a `[..]` constructor, a variable of a built-in type)
/// decides an overloaded call to CERTAIN; shapes that fit several overloads (an integer literal, `$FF`,
/// `Ord(N)`) stay ambiguous, and no Put / Tag / Log call site loses its edge.</summary>
/// <remarks>Twin of tests\callresolve\run_overload_argshape.ps1. The old runner has 4 Check lines executing
/// 18 times (13 CertainTo, 3 StaysAmbiguous -- 2.2 EXPRTYPE moved DriveInt / DriveHex to CertainTo in both twins; the DriveInt numeric control, the no-lost-edge check); this
/// twin makes 18 tests, one per executed check (18 checks -> 18 tests). The old runner read the edges with
/// a python helper; the twin reads the same rows with `sql`. The embedded fixture was extracted verbatim
/// to tests\callresolve\fixtures\ovlshape. Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_overload_argshape.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrOverloadArgshapeTest = class
  strict private
    FWork: string;
    FFrom: TArray<string>;
    FCallee: TArray<string>;
    FConf: TArray<string>;
    FSig: TArray<string>;
    FNoEdge: TArray<string>;
    function SiteIndex(const pFrom, pCallee: string): Integer;
    function Detail(const pFrom, pCallee: string): string;
  public
    /// <summary>Indexes the fixture and reads every Put / Tag / Log edge once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The call site binds an overload whose signature matches the pattern, CERTAIN.</summary>
    /// <param name="pFrom">Enclosing routine.</param>
    /// <param name="pCallee">Called name.</param>
    /// <param name="pPattern">Regular expression over the target signature.</param>
    [Test]
    [TestCase('DriveFloat Put(Double) for 1.5', 'DriveFloat,Put,A: Double')]
    [TestCase('DriveNegFloat Put(Double) for -2.5e3', 'DriveNegFloat,Put,A: Double')]
    [TestCase('DriveStr Put(string) for a string literal', 'DriveStr,Put,A: string')]
    [TestCase('DriveSet Put(array of Integer) for [1, 2]', 'DriveSet,Put,array of Integer')]
    [TestCase('DriveNamedInt Tag(TMyInt) for 5', 'DriveNamedInt,Tag,TMyInt')]
    [TestCase('DriveStrVar Put(string) for a string variable', 'DriveStrVar,Put,A: string')]
    [TestCase('DriveFloatVar Put(Double) for a Double variable', 'DriveFloatVar,Put,A: Double')]
    [TestCase('DriveIntVar Put(Integer) for an Integer variable', 'DriveIntVar,Put,A: Integer\)')]
    [TestCase('DriveInt Put(Integer) for an integer literal (smallest range, not Double)', 'DriveInt,Put,A: Integer\)')]
    [TestCase('DriveHex Put(Integer) for $FF (smallest range, not Double)', 'DriveHex,Put,A: Integer\)')]
    [TestCase('DriveLogInt the 3-parameter Log for an integer literal', 'DriveLogInt,Log,^(?!.*array of const).*ALevel')]
    [TestCase('DriveLogSet the array-of-const Log for [GetLevel]', 'DriveLogSet,Log,array of const')]
    [TestCase('DriveLogMultiline the array-of-const Log for a [..] on its own line', 'DriveLogMultiline,Log,array of const')]
    procedure CertainTo(const pFrom, pCallee, pPattern: string);
    /// <summary>The call site stays ambiguous.</summary>
    /// <param name="pFrom">Enclosing routine.</param>
    /// <param name="pCallee">Called name.</param>
    [Test]
    [TestCase('DriveUnknown Ord(N) is an expression of unknown shape', 'DriveUnknown,Put')]
    [TestCase('DriveNamedStr a string literal may suit TMyInt as far as the resolver knows', 'DriveNamedStr,Tag')]
    [TestCase('DriveLogUnknown GetLevel + 1 is an expression of unknown shape', 'DriveLogUnknown,Log')]
    procedure StaysAmbiguous(const pFrom, pCallee: string);
    /// <summary>DriveInt still targets a numeric overload (Integer or Double), never the array one.</summary>
    [Test] procedure DriveIntTargetsNumericOverload;
    /// <summary>no Put / Tag / Log call site lost its edge.</summary>
    [Test] procedure NoCallSiteLostItsEdge;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.CR,
  DLT.Json,
  DLT.WorkDir;

function TDLCrOverloadArgshapeTest.SiteIndex(const pFrom, pCallee: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(FFrom) do
    if (FFrom[I] = pFrom) and (FCallee[I] = pCallee) then
      Exit(I);
end;

function TDLCrOverloadArgshapeTest.Detail(const pFrom, pCallee: string): string;
begin
  var I: Integer:= SiteIndex(pFrom, pCallee);
  Result:= if I < 0 then 'conf= sig=<no edge>' else 'conf=' + FConf[I] + ' sig=' + FSig[I];
end;

procedure TDLCrOverloadArgshapeTest.SetupFixture;
begin
  var Src: string;
  FWork:= TCR.Stage('ovlshape', ['ovlshape\ovlshape.pas'], Src);
  var Db: string:= TPath.Combine(FWork, 'ovlshape.sqlite');
  TCR.Index(Src, Db, FWork);
  var R: TDLSqlResult:= TCR.Sql(Db, FWork,
    'SELECT enc.name AS f, r.name_text AS callee, ce.confidence AS conf, tgt.signature AS sig FROM refs r ' +
    'JOIN call_edges ce ON ce.ref_id = r.id JOIN symbols enc ON enc.id = r.enclosing_symbol_id ' +
    'JOIN symbols tgt ON tgt.id = ce.target_symbol_id ' +
    'WHERE r.kind IN (''call'', ''member-access'') AND r.name_text IN (''Put'', ''Tag'', ''Log'')');
  for var I: Integer:= 0 to R.RowCount - 1 do
  begin
    FFrom:= FFrom + [R.Cell(I, 'f')];
    FCallee:= FCallee + [R.Cell(I, 'callee')];
    FConf:= FConf + [R.Cell(I, 'conf')];
    FSig:= FSig + [R.Cell(I, 'sig')];
  end;
  var N: TDLSqlResult:= TCR.Sql(Db, FWork,
    'SELECT enc.name AS f, r.name_text AS callee FROM refs r JOIN symbols enc ON enc.id = r.enclosing_symbol_id ' +
    'WHERE r.kind IN (''call'', ''member-access'') AND r.name_text IN (''Put'', ''Tag'', ''Log'') ' +
    'GROUP BY r.enclosing_symbol_id, r.name_text, r.start_line, r.start_col ' +
    'HAVING SUM(EXISTS(SELECT 1 FROM call_edges ce WHERE ce.ref_id = r.id)) = 0');
  for var I: Integer:= 0 to N.RowCount - 1 do
    FNoEdge:= FNoEdge + [N.Cell(I, 'f') + '/' + N.Cell(I, 'callee')];
end;

procedure TDLCrOverloadArgshapeTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrOverloadArgshapeTest.CertainTo(const pFrom, pCallee, pPattern: string);
begin
  var I: Integer:= SiteIndex(pFrom, pCallee);
  Assert.IsTrue((I >= 0) and (FConf[I] = 'certain') and TRegEx.IsMatch(FSig[I], pPattern), pFrom + ' ' + Detail(pFrom, pCallee));
end;

procedure TDLCrOverloadArgshapeTest.StaysAmbiguous(const pFrom, pCallee: string);
begin
  var I: Integer:= SiteIndex(pFrom, pCallee);
  Assert.IsTrue((I >= 0) and (FConf[I] = 'ambiguous'), pFrom + ' ' + Detail(pFrom, pCallee));
end;

procedure TDLCrOverloadArgshapeTest.DriveIntTargetsNumericOverload;
begin
  var I: Integer:= SiteIndex('DriveInt', 'Put');
  Assert.IsTrue((I >= 0) and TRegEx.IsMatch(FSig[I], 'Integer\)|Double\)') and not TRegEx.IsMatch(FSig[I], 'array'),
    Detail('DriveInt', 'Put'));
end;

procedure TDLCrOverloadArgshapeTest.NoCallSiteLostItsEdge;
begin
  Assert.IsTrue(Length(FFrom) > 0, 'positive control: edges were read');
  Assert.IsTrue(Length(FNoEdge) = 0, 'unresolved=' + string.Join(',', FNoEdge));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrOverloadArgshapeTest);

end.
