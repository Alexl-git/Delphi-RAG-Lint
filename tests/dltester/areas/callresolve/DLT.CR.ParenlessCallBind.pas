unit DLT.CR.ParenlessCallBind;

/// <summary>A bare read of a parameterless routine (`X := NextId;`) binds as a CALL with one
/// certain edge; shadowed names, procedure values, overload sets, with-scopes and fields do not;
/// the index log counts the candidates; find-callers does not double-list; a SCOPED re-index
/// that adds a shadowing local unbinds the reads.</summary>
/// <remarks>Twin of tests\callresolve\run_parenless_call_bind.ps1 (38 executed checks -> 38
/// tests: the looped checks 2, 4, 4c and 4b are [TestCase] rows of one method each; same
/// expectations; fixtures fixtures\parenless\*). Check 6 mutates the fixture and re-indexes, so it
/// runs on its OWN scratch copy and the other tests never see the mutation. Category
/// callresolve.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json;

type
  /// <summary>run_parenless_call_bind.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrParenlessCallBindTest = class
  strict private
    FWork: string;
    FDb: string;
    FUse: string;
    FIndexLog: string;
    function LineOf(const pPath, pMarker: string): Integer;
    function RefsAt(const pDb, pWork: string; pLine: Integer; const pName: string): TDLSqlResult;
    function ReadRows(const pDb, pWork: string; pLine: Integer; const pName: string): TArray<Integer>;
  public
    /// <summary>Indexes the parenless fixtures once and keeps the index log.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Check 1: statement-position NextId; is a bound call ref.</summary>
    [Test] procedure Check1StatementCallIsBound;
    /// <summary>Check 2: the read ref owns one certain edge to the routine.</summary>
    /// <param name="pMarker">Fixture marker.</param>
    /// <param name="pName">Ref name.</param>
    /// <param name="pTail">Expected target qualified-name suffix.</param>
    [Test]
    [TestCase('POS-ASSERT', 'POS-ASSERT,NextId,uParenlessLib.NextId')]
    [TestCase('POS-ASSIGN', 'POS-ASSIGN,NextId,uParenlessLib.NextId')]
    [TestCase('POS-ARG', 'POS-ARG,NextId,uParenlessLib.NextId')]
    [TestCase('POS-ARG-SPLIT', 'POS-ARG-SPLIT,NextId,uParenlessLib.NextId')]
    [TestCase('POS-NESTED', 'POS-NESTED,Local,Local')]
    [TestCase('POS-METHOD', 'POS-METHOD,Tick,TCounter.Tick')]
    [TestCase('POS-SELF', 'POS-SELF,Tick,TCounter.Tick')]
    procedure Check2PositiveReadOwnsCertainEdge(const pMarker, pName, pTail: string);
    /// <summary>Check 3: POS-STMT still owns exactly ONE edge (no twin).</summary>
    [Test] procedure Check3NoTwinOnStatementCall;
    /// <summary>Check 4: the name is not bound as a call of itself.</summary>
    /// <param name="pMarker">Fixture marker.</param>
    /// <param name="pName">Ref name.</param>
    /// <param name="pProcValue">1 when the site is a procedure-VALUE site (identity may bind).</param>
    [Test]
    [TestCase('NEG-LOCAL', 'NEG-LOCAL,NextId,0')]
    [TestCase('NEG-PROCTYPED-VAR', 'NEG-PROCTYPED-VAR,NextId,0')]
    [TestCase('NEG-PROCVAR', 'NEG-PROCVAR,NextId,1')]
    [TestCase('NEG-ADDR', 'NEG-ADDR,NextId,1')]
    [TestCase('NEG-PROCARG', 'NEG-PROCARG,NextId,1')]
    [TestCase('NEG-PROCARG-SPLIT', 'NEG-PROCARG-SPLIT,NextId,1')]
    [TestCase('NEG-PROCARG-QUAL', 'NEG-PROCARG-QUAL,NextId,1')]
    [TestCase('NEG-PROCARG-FUNC', 'NEG-PROCARG-FUNC,NextId,1')]
    [TestCase('NEG-PARAMS', 'NEG-PARAMS,NextKey,1')]
    [TestCase('NEG-OVERLOAD', 'NEG-OVERLOAD,Pick,0')]
    [TestCase('NEG-WITH', 'NEG-WITH,NextId,0')]
    [TestCase('NEG-FIELD', 'NEG-FIELD,NextId,0')]
    [TestCase('NEG-PROPGETTER', 'NEG-PROPGETTER,NextId,0')]
    [TestCase('NEG-PROPERTY', 'NEG-PROPERTY,Total,0')]
    procedure Check4NotBoundAsCall(const pMarker, pName, pProcValue: string);
    /// <summary>Check 4c: a procedure value binds identity, never a CALL edge: since 1.68 (EXT168-GH24ADDR, GitHub #24)
    /// its one call_edges row is an 'address' edge to the routine, which also carries the identity.</summary>
    /// <param name="pMarker">Fixture marker.</param>
    /// <param name="pName">Ref name.</param>
    [Test]
    [TestCase('NEG-PROCVAR', 'NEG-PROCVAR,NextId')]
    [TestCase('NEG-ADDR', 'NEG-ADDR,NextId')]
    [TestCase('NEG-PROCARG', 'NEG-PROCARG,NextId')]
    [TestCase('NEG-PROCARG-SPLIT', 'NEG-PROCARG-SPLIT,NextId')]
    [TestCase('NEG-PROCARG-QUAL', 'NEG-PROCARG-QUAL,NextId')]
    [TestCase('NEG-PROCARG-FUNC', 'NEG-PROCARG-FUNC,NextId')]
    [TestCase('NEG-PARAMS', 'NEG-PARAMS,NextKey')]
    procedure Check4cProcedureValueBindsIdentity(const pMarker, pName: string);
    /// <summary>Check 4c: the overload-set negative stays unbound (not decidable).</summary>
    [Test] procedure Check4cOverloadStaysUnbound;
    /// <summary>Check 4b: the read binds the member it names.</summary>
    /// <param name="pMarker">Fixture marker.</param>
    /// <param name="pName">Ref name.</param>
    /// <param name="pQName">Expected member qualified name.</param>
    [Test]
    [TestCase('NEG-WITH', 'NEG-WITH,NextId,uParenlessUse.THolder.NextId')]
    [TestCase('NEG-FIELD', 'NEG-FIELD,NextId,uParenlessUse.THolder.NextId')]
    [TestCase('NEG-PROPERTY', 'NEG-PROPERTY,Total,uParenlessUse.TCounter.Total')]
    [TestCase('NEG-PROPGETTER', 'NEG-PROPGETTER,NextId,uParenlessUse.TPropHolder.NextId')]
    procedure Check4bReadBindsMember(const pMarker, pName, pQName: string);
    /// <summary>Check 5: the parenless counters line of the index log.</summary>
    [Test] procedure Check5IndexLogCounters;
    /// <summary>Check 7: find-callers --resolved lists 4 certain Driver rows, no double listing, real callbacks kept.</summary>
    [Test] procedure Check7ConsumerReach;
    /// <summary>Check 6: a SCOPED re-index with a new shadowing local unbinds the three Driver reads.</summary>
    [Test] procedure Check6ScopedReindexUnbinds;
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

const
  FILES: array[0..3] of string = ('parenless\uFillerA.pas', 'parenless\uFillerB.pas', 'parenless\uParenlessLib.pas', 'parenless\uParenlessUse.pas');

procedure TDLCrParenlessCallBindTest.SetupFixture;
begin
  var Src: string;
  FWork:= TCR.Stage('parenless', FILES, Src);
  FUse:= TPath.Combine(Src, 'uParenlessUse.pas');
  FDb:= TPath.Combine(FWork, 'parenless.sqlite');
  FIndexLog:= TDLEngine.Run(['index', Src, '--db', FDb], FWork).Both;
end;

procedure TDLCrParenlessCallBindTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLCrParenlessCallBindTest.LineOf(const pPath, pMarker: string): Integer;
begin
  // Anchored at end of line: POS-ARG is a prefix of POS-ARG-SPLIT.
  Result:= 0;
  var N: Integer:= 0;
  var Lines: TArray<string>:= TFile.ReadAllText(pPath).Replace(#13#10, #10).Split([#10]);
  for var I: Integer:= 0 to High(Lines) do
    if TRegEx.IsMatch(Lines[I], '// ' + TRegEx.Escape(pMarker) + '\s*$') then
    begin
      Inc(N);
      Result:= I + 1;
    end;
  if N <> 1 then
    raise EInvalidOpException.CreateFmt('marker ''%s'' found %d times in the fixture', [pMarker, N]);
end;

function TDLCrParenlessCallBindTest.RefsAt(const pDb, pWork: string; pLine: Integer; const pName: string): TDLSqlResult;
begin
  Result:= TCR.Sql(pDb, pWork,
    'SELECT r.id AS id, r.kind AS kind, coalesce(r.symbol_id, '''') AS sid, coalesce(s.kind, '''') AS sk, ' +
    'coalesce(s.qualified_name, '''') AS sq, coalesce(ce.target_symbol_id, '''') AS tid, coalesce(ce.confidence, '''') AS conf, coalesce(ce.edge_kind, '''') AS ek, ' +
    'coalesce(t.name, '''') AS tname, coalesce(t.qualified_name, '''') AS tq FROM refs r JOIN files f ON f.id = r.file_id ' +
    'LEFT JOIN symbols s ON s.id = r.symbol_id LEFT JOIN call_edges ce ON ce.ref_id = r.id LEFT JOIN symbols t ON t.id = ce.target_symbol_id ' +
    'WHERE f.path LIKE ''%uParenlessUse.pas'' AND r.start_line = ' + IntToStr(pLine) + ' AND r.name_text = ''' + pName + '''');
end;

function TDLCrParenlessCallBindTest.ReadRows(const pDb, pWork: string; pLine: Integer; const pName: string): TArray<Integer>;
begin
  Result:= nil;
  var R: TDLSqlResult:= RefsAt(pDb, pWork, pLine, pName);
  for var I: Integer:= 0 to R.RowCount - 1 do
    if R.Cell(I, 'kind') = 'read' then
      Result:= Result + [I];
end;

procedure TDLCrParenlessCallBindTest.Check1StatementCallIsBound;
begin
  var R: TDLSqlResult:= RefsAt(FDb, FWork, LineOf(FUse, 'POS-STMT'), 'NextId');
  var N: Integer:= 0;
  var Q: string:= '';
  for var I: Integer:= 0 to R.RowCount - 1 do
    if R.Cell(I, 'kind') = 'call' then
    begin
      Inc(N);
      Q:= R.Cell(I, 'tq');
    end;
  Assert.IsTrue((N = 1) and (Q = 'uParenlessLib.NextId'), 'call refs=' + IntToStr(N) + ' target=' + Q);
end;

procedure TDLCrParenlessCallBindTest.Check2PositiveReadOwnsCertainEdge(const pMarker, pName, pTail: string);
begin
  var R: TDLSqlResult:= RefsAt(FDb, FWork, LineOf(FUse, pMarker), pName);
  var Rows: TArray<Integer>:= ReadRows(FDb, FWork, LineOf(FUse, pMarker), pName);
  Assert.AreEqual(1, Integer(Length(Rows)), pMarker + ': read refs');
  var I: Integer:= Rows[0];
  Assert.IsTrue(R.Cell(I, 'tid') <> '', pMarker + ': no call edge');
  Assert.IsTrue(R.Cell(I, 'tq').EndsWith(pTail), pMarker + ': target ' + R.Cell(I, 'tq'));
  Assert.AreEqual('certain', R.Cell(I, 'conf'), pMarker + ': confidence');
  Assert.AreEqual(R.Cell(I, 'tid'), R.Cell(I, 'sid'), pMarker + ': refs.symbol_id vs edge target');
end;

procedure TDLCrParenlessCallBindTest.Check3NoTwinOnStatementCall;
begin
  var R: TDLSqlResult:= RefsAt(FDb, FWork, LineOf(FUse, 'POS-STMT'), 'NextId');
  var N: Integer:= 0;
  for var I: Integer:= 0 to R.RowCount - 1 do
    if R.Cell(I, 'tid') <> '' then
      Inc(N);
  Assert.AreEqual(1, N, 'edges on the statement line');
end;

procedure TDLCrParenlessCallBindTest.Check4NotBoundAsCall(const pMarker, pName, pProcValue: string);
begin
  var R: TDLSqlResult:= RefsAt(FDb, FWork, LineOf(FUse, pMarker), pName);
  Assert.IsTrue(R.RowCount >= 1, pMarker + ': positive control, the ref exists');
  var Bad: Integer:= 0;
  for var I: Integer:= 0 to R.RowCount - 1 do
  begin
    { 1.68 (EXT168-GH24ADDR): an 'address' edge to the name is not a call of it (check 4c pins it). }
    var CallEdgeToName: Boolean:= (R.Cell(I, 'tname') = pName) and (R.Cell(I, 'ek') <> 'address');
    var BoundToRoutine: Boolean:= (pProcValue = '0') and ((R.Cell(I, 'sk') = 'function') or (R.Cell(I, 'sk') = 'method')) and R.Cell(I, 'sq').EndsWith('.' + pName);
    if CallEdgeToName or BoundToRoutine then
      Inc(Bad);
  end;
  Assert.AreEqual(0, Bad, pMarker + ': refs bound as a call of ' + pName);
end;

procedure TDLCrParenlessCallBindTest.Check4cProcedureValueBindsIdentity(const pMarker, pName: string);
begin
  var R: TDLSqlResult:= RefsAt(FDb, FWork, LineOf(FUse, pMarker), pName);
  var Rows: TArray<Integer>:= ReadRows(FDb, FWork, LineOf(FUse, pMarker), pName);
  Assert.AreEqual(1, Integer(Length(Rows)), pMarker + ': read refs');
  Assert.AreEqual('uParenlessLib.' + pName, R.Cell(Rows[0], 'sq'), pMarker + ': bound symbol');
  Assert.AreEqual('uParenlessLib.' + pName, R.Cell(Rows[0], 'tq'), pMarker + ': address edge target');
  Assert.AreEqual('address', R.Cell(Rows[0], 'ek'), pMarker + ': edge kind (no CALL edge)');
end;

procedure TDLCrParenlessCallBindTest.Check4cOverloadStaysUnbound;
begin
  var R: TDLSqlResult:= RefsAt(FDb, FWork, LineOf(FUse, 'NEG-OVERLOAD'), 'Pick');
  var Rows: TArray<Integer>:= ReadRows(FDb, FWork, LineOf(FUse, 'NEG-OVERLOAD'), 'Pick');
  Assert.AreEqual(1, Integer(Length(Rows)), 'read refs');
  Assert.AreEqual('', R.Cell(Rows[0], 'sq'), 'bound symbol');
end;

procedure TDLCrParenlessCallBindTest.Check4bReadBindsMember(const pMarker, pName, pQName: string);
begin
  var R: TDLSqlResult:= RefsAt(FDb, FWork, LineOf(FUse, pMarker), pName);
  var Rows: TArray<Integer>:= ReadRows(FDb, FWork, LineOf(FUse, pMarker), pName);
  Assert.AreEqual(1, Integer(Length(Rows)), pMarker + ': read refs');
  Assert.AreEqual(pQName, R.Cell(Rows[0], 'sq'), pMarker + ': bound member');
end;

procedure TDLCrParenlessCallBindTest.Check5IndexLogCounters;
begin
  // 7 bound of 20 candidates, 7 address edges (1.67 EXT168-PIN RES REQ-1: the certain proc-value reads write an 'address' edge,
  // counted apart); declines: not-found 0, shadowed 5, not-callable 1, proc-value 7, with-scope 0, qualified 0, unreadable 0.
  var M: TMatch:= TRegEx.Match(FIndexLog, 'parenless: (\d+) of (\d+) bare read\(s\) bound as call\(s\), (\d+) address edge\(s\); declined not-found (\d+), shadowed (\d+), not-callable (\d+), proc-value (\d+), with-scope (\d+), qualified (\d+), unreadable (\d+)');
  Assert.IsTrue(M.Success, 'no `parenless:` line in the index output');
  var Got: string:= M.Groups[1].Value + ',' + M.Groups[2].Value + ',' + M.Groups[3].Value + ',' + M.Groups[4].Value + ',' +
    M.Groups[5].Value + ',' + M.Groups[6].Value + ',' + M.Groups[7].Value + ',' + M.Groups[8].Value + ',' + M.Groups[9].Value + ',' + M.Groups[10].Value;
  Assert.AreEqual('7,20,7,0,5,1,7,0,0,0', Got, M.Value);
end;

procedure TDLCrParenlessCallBindTest.Check7ConsumerReach;
begin
  var Rows: TArray<TG3Caller>:= TG3.FindCallers(FDb, FWork, 'NextId');
  var CertDriver: Integer:= 0;
  var CbLines: TArray<Integer>;
  for var C: TG3Caller in Rows do
  begin
    if (C.Confidence = 'certain') and (C.CallerQName = 'uParenlessUse.Driver') then
      Inc(CertDriver);
    if C.Confidence = 'callback' then
      CbLines:= CbLines + [C.Line];
  end;
  var Dbl: Integer:= 0;
  for var M: string in ['POS-ASSERT', 'POS-ASSIGN', 'POS-ARG'] do
    for var L: Integer in CbLines do
      if L = LineOf(FUse, M) then
        Inc(Dbl);
  var Lost: Integer:= 0;
  for var M: string in ['NEG-PROCVAR', 'NEG-PROCARG'] do
  begin
    var Found: Boolean:= False;
    for var L: Integer in CbLines do
      if L = LineOf(FUse, M) then
        Found:= True;
    if not Found then
      Inc(Lost);
  end;
  Assert.IsTrue((CertDriver = 4) and (Dbl = 0) and (Lost = 0),  // dl:ok magic-literal@751c -- REVIEWED 2026-12-03 DTEST1a: four certain Driver rows from the old runner check
    'certain=' + IntToStr(CertDriver) + ' doubleListed=' + IntToStr(Dbl) + ' lostCallbacks=' + IntToStr(Lost));
end;

procedure TDLCrParenlessCallBindTest.Check6ScopedReindexUnbinds;
begin
  var Src: string;
  var Work: string:= TCR.Stage('parenless6', FILES, Src);
  try
    var Use: string:= TPath.Combine(Src, 'uParenlessUse.pas');
    var Db: string:= TPath.Combine(Work, 'p6.sqlite');
    TDLEngine.Run(['index', Src, '--db', Db], Work);
    var Txt: string:= TFile.ReadAllText(Use);
    var Mut: string:= Txt.Replace('procedure Driver;'#13#10'var'#13#10'  N: Integer;', 'procedure Driver;'#13#10'var'#13#10'  N, NextId: Integer;');
    Assert.AreNotEqual(Txt, Mut, 'mutation anchor not found in uParenlessUse.pas');
    TDLWorkDir.WriteAsciiCrlf(Use, Mut);
    var Log2: string:= TDLEngine.Run(['index', Src, '--db', Db], Work).Both;
    var Scoped: Boolean:= Log2.Contains('starting SCOPED pass');
    var Total: Integer:= 0;
    var Still: Integer:= 0;
    for var M: string in ['POS-ASSERT', 'POS-ASSIGN', 'POS-ARG'] do
    begin
      var R: TDLSqlResult:= RefsAt(Db, Work, LineOf(Use, M), 'NextId');
      for var I: Integer in ReadRows(Db, Work, LineOf(Use, M), 'NextId') do
      begin
        Inc(Total);
        if (R.Cell(I, 'tid') <> '') or ((R.Cell(I, 'sid') <> '') and (R.Cell(I, 'sk') <> 'local_var')) then
          Inc(Still);
      end;
    end;
    var Meth: Integer:= 0;
    var MR: TDLSqlResult:= RefsAt(Db, Work, LineOf(Use, 'POS-METHOD'), 'Tick');
    for var I: Integer in ReadRows(Db, Work, LineOf(Use, 'POS-METHOD'), 'Tick') do
      if MR.Cell(I, 'tid') <> '' then
        Inc(Meth);
    Assert.IsTrue(Scoped and (Total = 3) and (Still = 0) and (Meth = 1),  // dl:ok magic-literal@83ed -- REVIEWED 2026-12-03 DTEST1a: three Driver reads from the old runner check
      'scoped=' + BoolToStr(Scoped, True) + ' reads=' + IntToStr(Total) + ' stillBound=' + IntToStr(Still) + ' methodEdge=' + IntToStr(Meth));
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrParenlessCallBindTest);

end.
