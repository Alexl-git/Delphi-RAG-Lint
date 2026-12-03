unit DLT.CR.OverloadExactVarType;

/// <summary>A same-arity overload set is decided by the EXACT declared type of a plain-identifier argument,
/// also for built-in family types (string, Integer, Int64, Double, Boolean, Byte); no exact match
/// (ShortString, a type alias, an expression) leaves the site ambiguous.</summary>
/// <remarks>Twin of tests\callresolve\run_overload_exact_var_type.ps1 (15 checks -> 15 tests, same
/// expectations; sources in tests\callresolve\fixtures\ovlexact). Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json;

type
  /// <summary>run_overload_exact_var_type.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrOverloadExactVarTypeTest = class
  strict private
    FWork: string;
    FRows: TDLSqlResult;
    function SiteRow(const pFrom: string): Integer;
    procedure CertainTo(const pFrom, pPattern: string);
    procedure StaysAmbiguous(const pFrom: string);
  public
    /// <summary>Stages and indexes the fixture, reads every WriteB / read call site.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>fixture produced call rows.</summary>
    [Test] procedure FixtureProducedCallRows;
    /// <summary>WStr binds `S: string`.</summary>
    [Test] procedure StringField;
    /// <summary>WI64 binds Int64.</summary>
    [Test] procedure Int64Field;
    /// <summary>WInt binds Integer.</summary>
    [Test] procedure IntegerField;
    /// <summary>WBool binds `ABool: Boolean`.</summary>
    [Test] procedure BooleanField;
    /// <summary>WByte binds Byte.</summary>
    [Test] procedure ByteField;
    /// <summary>WDbl binds Double.</summary>
    [Test] procedure DoubleField;
    /// <summary>WDate binds TDateTime.</summary>
    [Test] procedure DateTimeField;
    /// <summary>WLocal binds `S: string`.</summary>
    [Test] procedure StringLocal;
    /// <summary>WParam binds Integer.</summary>
    [Test] procedure IntegerParam;
    /// <summary>RStr binds `var S: string`.</summary>
    [Test] procedure ReadString;
    /// <summary>RI64 binds Int64.</summary>
    [Test] procedure ReadInt64;
    /// <summary>NegShort stays ambiguous (ShortString has no exact overload).</summary>
    [Test] procedure ShortStringStaysAmbiguous;
    /// <summary>NegAlias stays ambiguous (a distinct type alias has no exact overload).</summary>
    [Test] procedure AliasStaysAmbiguous;
    /// <summary>NegExpr stays ambiguous (an expression argument has no declared type).</summary>
    [Test] procedure ExpressionStaysAmbiguous;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.CR,
  DLT.CR.G1,
  DLT.WorkDir;

const
  MIN_ROWS = 14; // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST1a: the runner's lower bound of call rows

function TDLCrOverloadExactVarTypeTest.SiteRow(const pFrom: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to FRows.RowCount - 1 do
    if SameText(FRows.Cell(I, 'enc'), pFrom) then
      Exit(I);
end;

procedure TDLCrOverloadExactVarTypeTest.CertainTo(const pFrom, pPattern: string);
begin
  var I: Integer:= SiteRow(pFrom);
  Assert.IsTrue(I >= 0, 'no site ' + pFrom);
  Assert.IsTrue((FRows.Cell(I, 'conf') = 'certain') and TRegEx.IsMatch(FRows.Cell(I, 'sig'), pPattern) and (FRows.Cell(I, 'nullsym') = '0'),
    'conf=' + FRows.Cell(I, 'conf') + ' sig=' + FRows.Cell(I, 'sig') + ' nullsym=' + FRows.Cell(I, 'nullsym'));
end;

procedure TDLCrOverloadExactVarTypeTest.StaysAmbiguous(const pFrom: string);
begin
  var I: Integer:= SiteRow(pFrom);
  Assert.IsTrue(I >= 0, 'no site ' + pFrom);
  Assert.IsTrue((FRows.Cell(I, 'conf') = 'ambiguous') and (FRows.Cell(I, 'nullsym') = '1'),
    'conf=' + FRows.Cell(I, 'conf') + ' sig=' + FRows.Cell(I, 'sig') + ' nullsym=' + FRows.Cell(I, 'nullsym'));
end;

procedure TDLCrOverloadExactVarTypeTest.SetupFixture;
begin
  var Src: string;
  FWork:= TG1.StageFolder('ovlexact', 'ovlexact', Src);
  var Db: string:= TPath.Combine(FWork, 'xovl.sqlite');
  TCR.Index(Src, Db, FWork);
  FRows:= TCR.Sql(Db, FWork,
    'SELECT enc.name AS enc, r.name_text AS callee, coalesce(ce.confidence, '''') AS conf, coalesce(tgt.signature, '''') AS sig, ' +
    '(r.symbol_id IS NULL) AS nullsym FROM refs r JOIN symbols enc ON enc.id = r.enclosing_symbol_id ' +
    'LEFT JOIN call_edges ce ON ce.ref_id = r.id LEFT JOIN symbols tgt ON tgt.id = ce.target_symbol_id ' +
    'WHERE r.kind = ''call'' AND r.name_text IN (''WriteB'', ''read'')');
end;

procedure TDLCrOverloadExactVarTypeTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrOverloadExactVarTypeTest.FixtureProducedCallRows;
begin
  Assert.IsTrue(FRows.RowCount >= MIN_ROWS, 'rows=' + FRows.RowCount.ToString);
end;

procedure TDLCrOverloadExactVarTypeTest.StringField;
begin
  CertainTo('WStr', 'S: string');
end;

procedure TDLCrOverloadExactVarTypeTest.Int64Field;
begin
  CertainTo('WI64', 'Int64');
end;

procedure TDLCrOverloadExactVarTypeTest.IntegerField;
begin
  CertainTo('WInt', 'Integer');
end;

procedure TDLCrOverloadExactVarTypeTest.BooleanField;
begin
  CertainTo('WBool', 'ABool: Boolean');
end;

procedure TDLCrOverloadExactVarTypeTest.ByteField;
begin
  CertainTo('WByte', 'Byte');
end;

procedure TDLCrOverloadExactVarTypeTest.DoubleField;
begin
  CertainTo('WDbl', 'Double');
end;

procedure TDLCrOverloadExactVarTypeTest.DateTimeField;
begin
  CertainTo('WDate', 'TDateTime');
end;

procedure TDLCrOverloadExactVarTypeTest.StringLocal;
begin
  CertainTo('WLocal', 'S: string');
end;

procedure TDLCrOverloadExactVarTypeTest.IntegerParam;
begin
  CertainTo('WParam', 'Integer');
end;

procedure TDLCrOverloadExactVarTypeTest.ReadString;
begin
  CertainTo('RStr', 'var S: string');
end;

procedure TDLCrOverloadExactVarTypeTest.ReadInt64;
begin
  CertainTo('RI64', 'Int64');
end;

procedure TDLCrOverloadExactVarTypeTest.ShortStringStaysAmbiguous;
begin
  StaysAmbiguous('NegShort');
end;

procedure TDLCrOverloadExactVarTypeTest.AliasStaysAmbiguous;
begin
  StaysAmbiguous('NegAlias');
end;

procedure TDLCrOverloadExactVarTypeTest.ExpressionStaysAmbiguous;
begin
  StaysAmbiguous('NegExpr');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrOverloadExactVarTypeTest);

end.
