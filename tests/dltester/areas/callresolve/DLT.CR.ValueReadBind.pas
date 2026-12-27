unit DLT.CR.ValueReadBind;

/// <summary>Bare value reads bind to the nearest in-scope local, parameter, unit const or var
/// (own unit, used unit), with duplicate-name inline vars, anonymous-method scopes and closed
/// blocks decided by scope; ambiguous, unknown, `with`-scoped and Result reads stay unbound; no
/// value read owns a call edge; unit-level const/var reads own a member_accesses row.</summary>
/// <remarks>Twin of tests\callresolve\run_value_read_bind.ps1 (30 checks -> 30 tests: the looped
/// checks are [TestCase] rows; same expectations; fixtures fixtures\valuereads\*). Category
/// callresolve.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json;

type
  /// <summary>run_value_read_bind.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrValueReadBindTest = class
  strict private
    FWork: string;
    FDb: string;
    FUse: string;
    FIndexExit: Integer;
    FIndexLog: string;
    function ReadAt(const pMarker, pName: string): TDLSqlResult;
    function DeclId(const pMarker, pName: string): string;
    function RefAt(const pMarker, pKind, pName: string): TDLSqlResult;
    function ValueReadsLine: string;
  public
    /// <summary>Indexes the fixtures once and keeps the log.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>The read at a marker binds the expected symbol.</summary>
    /// <param name="pMarker">Fixture marker.</param>
    /// <param name="pName">Read name.</param>
    /// <param name="pWant">Expected qualified name.</param>
    [Test]
    [TestCase('R-LOCAL', 'R-LOCAL,L,uValUse.TVal.Run.L')]
    [TestCase('R-PARAM', 'R-PARAM,AErr,uValUse.TVal.Run.AErr')]
    [TestCase('R-UNIT-CONST', 'R-UNIT-CONST,CHECK_OK,uValUse.CHECK_OK')]
    [TestCase('R-USED-UNIT', 'R-USED-UNIT,GShared,uValLib.GShared')]
    [TestCase('R-SHADOW-LOCAL', 'R-SHADOW-LOCAL,GOwn,uValUse.TVal.Run.GOwn')]
    [TestCase('R-OUTER-LOCAL', 'R-OUTER-LOCAL,L,uValUse.TVal.Run.L')]
    [TestCase('NEG-MIDLINE-CONST', 'NEG-MIDLINE-CONST,CHECK_OK,uValUse.TVal.Calc2.CHECK_OK')] { 1.71: an inline const has a row; never the unit's CHECK_OK }
    [TestCase('NEG-AMBIGUOUS', 'NEG-AMBIGUOUS,GClash,uValLib2.GClash')] { 2.10: the unit named last wins; one in no index (uUnknown) hides it no more than GShared }
    procedure ReadBinds(const pMarker, pName, pWant: string);
    /// <summary>The read at a marker stays unbound.</summary>
    /// <param name="pMarker">Fixture marker.</param>
    /// <param name="pName">Read name.</param>
    [Test]
    [TestCase('NEG-NOT-FOUND', 'NEG-NOT-FOUND,GMissing')]
    [TestCase('NEG-WITH', 'NEG-WITH,L')]
    [TestCase('NEG-RESULT', 'NEG-RESULT,Result')]
    procedure ReadStaysUnbound(const pMarker, pName: string);
    /// <summary>The read stays unbound or binds its own local const.</summary>
    /// <param name="pMarker">Fixture marker.</param>
    /// <param name="pName">Read name.</param>
    /// <param name="pOwn">Qualified name of the local const it may bind.</param>
    [Test]
    [TestCase('NEG-LOCAL-CONST', 'NEG-LOCAL-CONST,LIMIT,uValUse.TVal.Run.LIMIT')]
    [TestCase('NEG-INNER-CONST', 'NEG-INNER-CONST,AErr,uValUse.TVal.Run.InnerConst.AErr')]
    procedure ReadUnboundOrOwnConst(const pMarker, pName, pOwn: string);
    /// <summary>The ref binds the nearest in-scope declaration (inline-var duplicates, anonymous scopes).</summary>
    /// <param name="pMarker">Fixture marker of the ref.</param>
    /// <param name="pKind">Ref kind.</param>
    /// <param name="pName">Ref name.</param>
    /// <param name="pDeclMarker">Marker of the declaration it must bind, or '-' for the first local Q.</param>
    [Test]
    [TestCase('DUP-FIRST-DECL', 'DUP-FIRST-DECL,read,i,DUP-FIRST-DECL')]
    [TestCase('DUP-SECOND-READ', 'DUP-SECOND-READ,read,i,DUP-SECOND-DECL')]
    [TestCase('DUPW-FIRST-WRITE', 'DUPW-FIRST-WRITE,write,K,DUPW-FIRST-DECL')]
    [TestCase('DUPW-FIRST-READ', 'DUPW-FIRST-READ,read,K,DUPW-FIRST-DECL')]
    [TestCase('DUPW-SECOND-WRITE', 'DUPW-SECOND-WRITE,write,K,DUPW-SECOND-DECL')]
    [TestCase('DUPW-SECOND-READ', 'DUPW-SECOND-READ,read,K,DUPW-SECOND-DECL')]
    [TestCase('R-BEFORE-ANON-VAR', 'R-BEFORE-ANON-VAR,read,H,ANON-INLINE-DECL')]
    [TestCase('R-ANON-SECTION-VAR', 'R-ANON-SECTION-VAR,read,H,ANON-SECTION-DECL')]
    [TestCase('R-INSCOPE-Q', 'R-INSCOPE-Q,read,Q,-')]
    procedure BindsNearestDeclaration(const pMarker, pKind, pName, pDeclMarker: string);
    /// <summary>NEG-OUTSCOPE-Q: a read of a closed block's Q stays unbound (ambiguous).</summary>
    [Test] procedure OutscopeQStaysUnbound;
    /// <summary>NEG-FIELD: FTotal is the member stream's (bound to the field).</summary>
    [Test] procedure FieldReadBelongsToMemberStream;
    /// <summary>NEG-ROUTINE: GetIt is never bound to a value.</summary>
    [Test] procedure RoutineReadNeverValue;
    /// <summary>No value-read binding owns a call edge; a local/param owns no member_accesses row; value rows are read, no accessor.</summary>
    [Test] procedure NoCallEdgeNoLocalMemberRow;
    /// <summary>Unit-level const/var reads DO own a member_accesses row.</summary>
    [Test] procedure UnitLevelReadsOwnMemberRow;
    /// <summary>The calls stage logs one `value-reads:` line.</summary>
    [Test] procedure ValueReadsLogLinePresent;
    /// <summary>value-reads: bound at least 6 of the offered reads.</summary>
    [Test] procedure ValueReadsBoundAtLeastSix;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.CR,
  DLT.CR.G3Util,
  DLT.Engine,
  DLT.WorkDir;

procedure TDLCrValueReadBindTest.SetupFixture;
begin
  var Src: string;
  FWork:= TCR.Stage('valueread', ['valuereads\uValLib.pas', 'valuereads\uValLib2.pas', 'valuereads\uValUse.pas'], Src);
  FUse:= TPath.Combine(Src, 'uValUse.pas');
  FDb:= TPath.Combine(FWork, 'valuereads.sqlite');
  var Idx: TDLRunResult:= TDLEngine.Run(['index', Src, '--db', FDb], FWork);
  FIndexExit:= Idx.ExitCode;
  FIndexLog:= Idx.Both;
end;

procedure TDLCrValueReadBindTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLCrValueReadBindTest.ReadAt(const pMarker, pName: string): TDLSqlResult;
begin
  Result:= TCR.Sql(FDb, FWork,
    'SELECT r.id AS id, coalesce(r.symbol_id, '''') AS sid, coalesce(t.qualified_name, '''') AS tq, coalesce(t.kind, '''') AS tk FROM refs r ' +
    'JOIN files f ON f.id = r.file_id LEFT JOIN symbols t ON t.id = r.symbol_id WHERE f.path LIKE ''%uValUse.pas'' AND r.kind = ''read'' ' +
    'AND r.start_line = ' + IntToStr(TG3.LineOf(FUse, '// ' + pMarker)) + ' AND r.name_text = ''' + pName + '''');
end;

function TDLCrValueReadBindTest.DeclId(const pMarker, pName: string): string;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT s.id AS id FROM symbols s JOIN files f ON f.id = s.file_id WHERE f.path LIKE ''%uValUse.pas'' ' +
    'AND s.kind = ''local_var'' AND s.name = ''' + pName + ''' AND s.start_line = ' + IntToStr(TG3.LineOf(FUse, '// ' + pMarker)));
  if R.RowCount <> 1 then
    raise EInvalidOpException.CreateFmt('declaration %s at ''%s'' found %d times', [pName, pMarker, R.RowCount]);
  Result:= R.Cell(0, 'id');
end;

function TDLCrValueReadBindTest.RefAt(const pMarker, pKind, pName: string): TDLSqlResult;
begin
  Result:= TCR.Sql(FDb, FWork,
    'SELECT r.id AS id, coalesce(r.symbol_id, '''') AS sid FROM refs r JOIN files f ON f.id = r.file_id WHERE f.path LIKE ''%uValUse.pas'' ' +
    'AND r.kind = ''' + pKind + ''' AND r.start_line = ' + IntToStr(TG3.LineOf(FUse, '// ' + pMarker)) + ' AND r.name_text = ''' + pName + '''');
end;

function TDLCrValueReadBindTest.ValueReadsLine: string;
begin
  Result:= '';
  var N: Integer:= 0;
  for var L: string in FIndexLog.Replace(#13#10, #10).Split([#10]) do
    if TRegEx.IsMatch(L, 'value-reads: (\d+) of (\d+)') then
    begin
      Inc(N);
      Result:= L;
    end;
  if N <> 1 then
    Result:= '';
end;

procedure TDLCrValueReadBindTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIndexExit, 'index exit code');
end;

procedure TDLCrValueReadBindTest.ReadBinds(const pMarker, pName, pWant: string);
begin
  var R: TDLSqlResult:= ReadAt(pMarker, pName);
  Assert.AreEqual(1, R.RowCount, 'rows');
  Assert.AreEqual(pWant, R.Cell(0, 'tq'), pMarker + ' binds ' + pName);
end;

procedure TDLCrValueReadBindTest.ReadStaysUnbound(const pMarker, pName: string);
begin
  var R: TDLSqlResult:= ReadAt(pMarker, pName);
  Assert.AreEqual(1, R.RowCount, 'rows');
  Assert.AreEqual('', R.Cell(0, 'sid'), pMarker + ' bound to ' + R.Cell(0, 'tq'));
end;

procedure TDLCrValueReadBindTest.ReadUnboundOrOwnConst(const pMarker, pName, pOwn: string);
begin
  var R: TDLSqlResult:= ReadAt(pMarker, pName);
  Assert.AreEqual(1, R.RowCount, 'rows');
  Assert.IsTrue((R.Cell(0, 'sid') = '') or (R.Cell(0, 'tq') = pOwn), pMarker + ' bound to ' + R.Cell(0, 'tq'));
end;

procedure TDLCrValueReadBindTest.BindsNearestDeclaration(const pMarker, pKind, pName, pDeclMarker: string);
begin
  var Want: string;
  if pDeclMarker = '-' then  // dl:ok ifthen-to-if-expression@a214 -- REVIEWED 2026-12-03 DTEST1a-3: two-branch assignment kept to mirror the old runner check
    Want:= TCR.Sql(FDb, FWork, 'SELECT s.id AS id FROM symbols s WHERE s.kind = ''local_var'' AND s.name = ''Q''').Cell(0, 'id')
  else
    Want:= DeclId(pDeclMarker, pName);
  var R: TDLSqlResult:= RefAt(pMarker, pKind, pName);
  Assert.AreEqual(1, R.RowCount, 'rows');
  Assert.AreEqual(Want, R.Cell(0, 'sid'), pMarker + ' bound symbol id');
end;

procedure TDLCrValueReadBindTest.OutscopeQStaysUnbound;
begin
  var R: TDLSqlResult:= RefAt('NEG-OUTSCOPE-Q', 'read', 'Q');
  Assert.AreEqual(1, R.RowCount, 'rows');
  Assert.AreEqual('', R.Cell(0, 'sid'), 'bound symbol id');
end;

procedure TDLCrValueReadBindTest.FieldReadBelongsToMemberStream;
begin
  var R: TDLSqlResult:= ReadAt('NEG-FIELD', 'FTotal');
  Assert.AreEqual(1, R.RowCount, 'rows');
  Assert.AreEqual('field', R.Cell(0, 'tk'), 'bound kind');
end;

procedure TDLCrValueReadBindTest.RoutineReadNeverValue;
begin
  var R: TDLSqlResult:= ReadAt('NEG-ROUTINE', 'GetIt');
  Assert.AreEqual(1, R.RowCount, 'rows');
  var K: string:= R.Cell(0, 'tk');
  Assert.IsFalse((K = 'local_var') or (K = 'param') or (K = 'const') or (K = 'var'), 'bound kind ' + K);
end;

procedure TDLCrValueReadBindTest.NoCallEdgeNoLocalMemberRow;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT COUNT(*) AS n FROM refs r JOIN symbols t ON t.id = r.symbol_id WHERE r.kind = ''read'' ' +
    'AND t.kind IN (''local_var'',''param'',''const'',''var'') AND (r.id IN (SELECT ref_id FROM call_edges) ' +
    'OR (t.kind IN (''local_var'',''param'') AND r.id IN (SELECT ref_id FROM member_accesses)) ' +
    'OR r.id IN (SELECT ref_id FROM member_accesses WHERE mode <> ''read'' OR accessor_symbol_id IS NOT NULL))');
  Assert.AreEqual('0', R.Cell(0, 'n'), 'offending value-read rows');
end;

procedure TDLCrValueReadBindTest.UnitLevelReadsOwnMemberRow;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT COUNT(*) AS n FROM refs r JOIN symbols t ON t.id = r.symbol_id JOIN member_accesses ma ON ma.ref_id = r.id ' +
    'WHERE r.kind = ''read'' AND t.kind IN (''const'',''var'')');
  Assert.IsTrue(StrToInt(R.Cell(0, 'n')) > 0, 'n=' + R.Cell(0, 'n'));
end;

procedure TDLCrValueReadBindTest.ValueReadsLogLinePresent;
begin
  Assert.IsTrue(ValueReadsLine <> '', 'no (or several) value-reads: lines in the index output');
end;

procedure TDLCrValueReadBindTest.ValueReadsBoundAtLeastSix;
begin
  var L: string:= ValueReadsLine;
  Assert.IsTrue(L <> '', 'no value-reads: line');
  var M: TMatch:= TRegEx.Match(L, 'value-reads: (\d+) of (\d+)');
  Assert.IsTrue(StrToInt(M.Groups[1].Value) >= 6, L);  // dl:ok magic-literal@0529 -- REVIEWED 2026-12-03 DTEST1a: minimum bound-read count from the old runner check
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrValueReadBindTest);

end.
