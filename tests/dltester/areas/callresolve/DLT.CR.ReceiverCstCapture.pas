unit DLT.CR.ReceiverCstCapture;

/// <summary>The receiver of a qualified call / member access is a PARSE fact (refs.receiver_text), not a
/// re-read source line: fluent chains continued on the next line, dots at line end, comments inside the
/// receiver, `(X as T).M`, hard casts and function-call segments all keep their receiver text and bind
/// when typable; untyped heads bind nothing; a second resolve is idempotent; a shifted source keeps
/// every receiver text.</summary>
/// <remarks>Twin of tests\callresolve\run_receiver_cst_capture.ps1 (35 checks -> 35 tests, same
/// expectations). All probes run in SetupFixture, before the idempotency and stale-source steps change
/// the DB and the staged unit. Category callresolve.</remarks>

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework;

type
  /// <summary>run_receiver_cst_capture.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrReceiverCstCaptureTest = class
  strict private
    FWork: string;
    FDb: string;
    FPas: string;
    FIndexExit: Integer;
    FLocated: Boolean;
    FBad: string;
    FIdempotent: Boolean;
    FStaleKeeps: Boolean;
    FFacts: TDictionary<string, string>;
    function LineOf(const pNeedle: string): Integer;
    procedure Probe(const pId, pNeedle, pName, pKind: string);
    function Snapshot(pNoEdges: Boolean): string;
    procedure Want(const pKey, pExpected: string);
  public
    /// <summary>Indexes, probes every site, then runs the idempotency and stale-source steps.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>fixture statements located.</summary>
    [Test] procedure FixtureStatementsLocated;
    /// <summary>positive control: O.L.K receiver.</summary>
    [Test] procedure PcReceiver;
    /// <summary>positive control: O.L.K -> TLeaf.K.</summary>
    [Test] procedure PcBound;
    /// <summary>P1a receiver of the continued Mk is O.Mk('a').</summary>
    [Test] procedure P1aReceiver;
    /// <summary>P1a continued Mk -> TInner.Mk.</summary>
    [Test] procedure P1aBound;
    /// <summary>P1b receiver of K is O.Mk('a').Mk('b').Leaf.</summary>
    [Test] procedure P1bReceiver;
    /// <summary>P1b K -> TLeaf.K.</summary>
    [Test] procedure P1bBound;
    /// <summary>P2 dot at line end: receiver O.</summary>
    [Test] procedure P2Receiver;
    /// <summary>P2 Mk -> TInner.Mk.</summary>
    [Test] procedure P2Bound;
    /// <summary>P3 receiver O.Mk('d').L.</summary>
    [Test] procedure P3Receiver;
    /// <summary>P3 call segment then property: K -> TLeaf.K.</summary>
    [Test] procedure P3Bound;
    /// <summary>P4 comment dropped: receiver (O as TInner).Leaf.</summary>
    [Test] procedure P4Receiver;
    /// <summary>P4 K -> TLeaf.K.</summary>
    [Test] procedure P4Bound;
    /// <summary>P6 receiver keeps the blank after the parenthesis.</summary>
    [Test] procedure P6Receiver;
    /// <summary>P6 K -> TLeaf.K.</summary>
    [Test] procedure P6Bound;
    /// <summary>P5 receiver M.</summary>
    [Test] procedure P5Receiver;
    /// <summary>P5 interface head -> ICopy.Run.</summary>
    [Test] procedure P5Bound;
    /// <summary>R5 (X as T).M emits member-access L, receiver (O as TInner).</summary>
    [Test] procedure R5Receiver;
    /// <summary>R5 L -> TInner.L.</summary>
    [Test] procedure R5Bound;
    /// <summary>H1 T(X).M emits member-access L, receiver TInner(O).</summary>
    [Test] procedure H1Receiver;
    /// <summary>H1 hard cast: L -> TInner.L.</summary>
    [Test] procedure H1Bound;
    /// <summary>H2 F(X).M emits member-access L, receiver Twin(O).</summary>
    [Test] procedure H2Receiver;
    /// <summary>H2 function, not a cast: L -> TInner.L via the result type.</summary>
    [Test] procedure H2Bound;
    /// <summary>H3 the ref exists (the no-binding check is not vacuous).</summary>
    [Test] procedure H3RefExists;
    /// <summary>H3 undeclared head Nope(O): L has NO binding.</summary>
    [Test] procedure H3NoBinding;
    /// <summary>N1 receiver Undeclared.Mk('x').</summary>
    [Test] procedure N1Receiver;
    /// <summary>N1 untyped head: K has NO binding.</summary>
    [Test] procedure N1KNoBinding;
    /// <summary>N1 untyped head: Mk has NO binding.</summary>
    [Test] procedure N1MkNoBinding;
    /// <summary>N2 untyped call segment: K has NO binding.</summary>
    [Test] procedure N2NoBinding;
    /// <summary>N3 bare K: receiver '' after resolve.</summary>
    [Test] procedure N3Receiver;
    /// <summary>N3 bare K has NO binding.</summary>
    [Test] procedure N3NoBinding;
    /// <summary>no receiver starts with . or spans a line break.</summary>
    [Test] procedure NoMalformedReceivers;
    /// <summary>idempotency: a second resolve changes no receiver or edge.</summary>
    [Test] procedure SecondResolveIdempotent;
    /// <summary>stale control: every receiver keeps its text in a shifted source.</summary>
    [Test] procedure StaleSourceKeepsReceiverText;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Defaults,
  DLT.CR,
  DLT.CR.G1,
  DLT.Engine,
  DLT.Json,
  DLT.WorkDir;

function TDLCrReceiverCstCaptureTest.LineOf(const pNeedle: string): Integer;
begin
  Result:= TG1.LineOfTrimmed(FPas, pNeedle);
end;

procedure TDLCrReceiverCstCaptureTest.Probe(const pId, pNeedle, pName, pKind: string);
begin
  var Ln: string:= LineOf(pNeedle).ToString;
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT COALESCE(receiver_text, ''<null>'') AS t FROM refs WHERE kind = ''' + pKind + ''' AND start_line = ' + Ln +  // dl:ok sql-injection-concat@5064 -- REVIEWED 2026-12-03 DTEST1a-3: SQL text is built from test-controlled constants against a throwaway fixture DB, never user input
    ' AND name_text = ''' + pName + '''');
  FFacts.AddOrSetValue(pId + '.rcv', if R.RowCount <> 1 then '<' + R.RowCount.ToString + ' refs>' else R.Cell(0, 't'));
  var B: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT DISTINCT s.qualified_name AS q FROM refs r JOIN symbols s ON s.id = r.symbol_id WHERE r.start_line = ' + Ln +  // dl:ok sql-injection-concat@0e30 -- REVIEWED 2026-12-03 DTEST1a-3: SQL text is built from test-controlled constants against a throwaway fixture DB, never user input
    ' AND r.name_text = ''' + pName + ''' AND r.kind IN (''call'',''member-access'') ' +
    'UNION SELECT s.qualified_name FROM refs r JOIN call_edges ce ON ce.ref_id = r.id JOIN symbols s ON s.id = ce.target_symbol_id ' +
    'WHERE r.start_line = ' + Ln + ' AND r.name_text = ''' + pName + '''');
  var Q: TArray<string>:= nil;
  for var I: Integer:= 0 to B.RowCount - 1 do
    Q:= Q + [B.Cell(I, 'q')];
  TArray.Sort<string>(Q, TStringComparer.Ordinal);
  FFacts.AddOrSetValue(pId + '.bound', string.Join(';', Q));
end;

function TDLCrReceiverCstCaptureTest.Snapshot(pNoEdges: Boolean): string;
begin
  var Tail: string:= if pNoEdges then '''''' else 'COALESCE(s.qualified_name,'''')';
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT r.kind || '':'' || r.name_text || '':'' || r.start_col || '':'' || COALESCE(r.receiver_text,''<null>'') || ''->'' || ' + Tail +
    ' AS k FROM refs r LEFT JOIN call_edges ce ON ce.ref_id = r.id LEFT JOIN symbols s ON s.id = ce.target_symbol_id ' +
    'WHERE r.kind IN (''call'',''member-access'') ORDER BY r.start_line, r.start_col, r.kind');
  Result:= '';
  for var I: Integer:= 0 to R.RowCount - 1 do
    Result:= Result + (if I = 0 then '' else #10) + R.Cell(I, 'k');
end;

procedure TDLCrReceiverCstCaptureTest.Want(const pKey, pExpected: string);
begin
  Assert.AreEqual(pExpected, FFacts[pKey], pKey);  // dl:ok dictionary-get-without-check@e251 -- REVIEWED 2026-12-03 DTEST1a-3: key was just stored by the fixture; a miss is a test failure
end;

procedure TDLCrReceiverCstCaptureTest.SetupFixture;
begin
  FFacts:= TDictionary<string, string>.Create;
  var Src: string;
  FWork:= TG1.StageFolder('recvcst', 'recvcst', Src);
  FDb:= TPath.Combine(FWork, 'recvcst.sqlite');
  FPas:= TPath.Combine(Src, 'uRecvCst.pas');
  FIndexExit:= TCR.Index(Src, FDb, FWork).ExitCode;
  FLocated:= True;
  for var N: string in ['.Mk(''b'').Leaf.K;', 'Mk(''c'');', 'O.L.K;', 'O.Mk(''d'').L.K;',
    '(O as TInner) { note } .Leaf.K;', '(O.Mk(''e'') as TInner).L.K;', 'M.Run;', 'X:= (O as TInner).L;',
    'Undeclared.Mk(''x'').K;', 'O.Missing(''x'').K;', 'K;', 'X:= TInner(O).L;', 'X:= Twin(O).L;', 'X:= Nope(O).L;'] do
    if LineOf(N) = -1 then
      FLocated:= False;
  Probe('pc', 'O.L.K;', 'K', 'call');
  Probe('p1a', '.Mk(''b'').Leaf.K;', 'Mk', 'call');
  Probe('p1b', '.Mk(''b'').Leaf.K;', 'K', 'call');
  Probe('p2', 'Mk(''c'');', 'Mk', 'call');
  Probe('p3', 'O.Mk(''d'').L.K;', 'K', 'call');
  Probe('p4', '(O as TInner) { note } .Leaf.K;', 'K', 'call');
  Probe('p6', '(O.Mk(''e'') as TInner).L.K;', 'K', 'call');
  Probe('p5', 'M.Run;', 'Run', 'call');
  Probe('r5', 'X:= (O as TInner).L;', 'L', 'member-access');
  Probe('h1', 'X:= TInner(O).L;', 'L', 'member-access');
  Probe('h2', 'X:= Twin(O).L;', 'L', 'member-access');
  Probe('h3', 'X:= Nope(O).L;', 'L', 'member-access');
  Probe('n1k', 'Undeclared.Mk(''x'').K;', 'K', 'call');
  Probe('n1m', 'Undeclared.Mk(''x'').K;', 'Mk', 'call');
  Probe('n2', 'O.Missing(''x'').K;', 'K', 'call');
  Probe('n3', 'K;', 'K', 'call');
  var Bad: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT name_text || ''@'' || start_line || '' ['' || receiver_text || '']'' AS b FROM refs ' +
    'WHERE receiver_text LIKE ''.%'' OR receiver_text LIKE ''%'' || char(10) || ''%'' OR receiver_text LIKE ''%'' || char(13) || ''%''');
  FBad:= '';
  for var I: Integer:= 0 to Bad.RowCount - 1 do
    FBad:= FBad + (if I = 0 then '' else ', ') + Bad.Cell(I, 'b');
  var Snap1: string:= Snapshot(False);
  var Text1: string:= Snapshot(True);
  TDLEngine.Run(['index', Src, '--db', FDb, '--resolve-only'], FWork);
  FIdempotent:= Snap1 = Snapshot(False);
  TFile.WriteAllText(FPas, '{ shifted }' + #13#10 + TFile.ReadAllText(FPas), TEncoding.ASCII);
  TDLEngine.Run(['index', Src, '--db', FDb, '--resolve-only'], FWork);
  FStaleKeeps:= Text1 = Snapshot(True);
end;

procedure TDLCrReceiverCstCaptureTest.TearDownFixture;
begin
  FFacts.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrReceiverCstCaptureTest.IndexExitsZero;
begin
  Assert.IsTrue(FIndexExit = 0, 'exit ' + FIndexExit.ToString);
end;

procedure TDLCrReceiverCstCaptureTest.FixtureStatementsLocated;
begin
  Assert.IsTrue(FLocated, 'a fixture statement was not found');
end;

procedure TDLCrReceiverCstCaptureTest.PcReceiver;
begin
  Want('pc.rcv', 'O.L');
end;

procedure TDLCrReceiverCstCaptureTest.PcBound;
begin
  Want('pc.bound', 'uRecvCst.TLeaf.K');
end;

procedure TDLCrReceiverCstCaptureTest.P1aReceiver;
begin
  Want('p1a.rcv', 'O.Mk(''a'')');
end;

procedure TDLCrReceiverCstCaptureTest.P1aBound;
begin
  Want('p1a.bound', 'uRecvCst.TInner.Mk');
end;

procedure TDLCrReceiverCstCaptureTest.P1bReceiver;
begin
  Want('p1b.rcv', 'O.Mk(''a'').Mk(''b'').Leaf');
end;

procedure TDLCrReceiverCstCaptureTest.P1bBound;
begin
  Want('p1b.bound', 'uRecvCst.TLeaf.K');
end;

procedure TDLCrReceiverCstCaptureTest.P2Receiver;
begin
  Want('p2.rcv', 'O');
end;

procedure TDLCrReceiverCstCaptureTest.P2Bound;
begin
  Want('p2.bound', 'uRecvCst.TInner.Mk');
end;

procedure TDLCrReceiverCstCaptureTest.P3Receiver;
begin
  Want('p3.rcv', 'O.Mk(''d'').L');
end;

procedure TDLCrReceiverCstCaptureTest.P3Bound;
begin
  Want('p3.bound', 'uRecvCst.TLeaf.K');
end;

procedure TDLCrReceiverCstCaptureTest.P4Receiver;
begin
  Want('p4.rcv', '(O as TInner).Leaf');
end;

procedure TDLCrReceiverCstCaptureTest.P4Bound;
begin
  Want('p4.bound', 'uRecvCst.TLeaf.K');
end;

procedure TDLCrReceiverCstCaptureTest.P6Receiver;
begin
  Want('p6.rcv', '(O.Mk(''e'') as TInner).L');
end;

procedure TDLCrReceiverCstCaptureTest.P6Bound;
begin
  Want('p6.bound', 'uRecvCst.TLeaf.K');
end;

procedure TDLCrReceiverCstCaptureTest.P5Receiver;
begin
  Want('p5.rcv', 'M');
end;

procedure TDLCrReceiverCstCaptureTest.P5Bound;
begin
  Want('p5.bound', 'uRecvCst.ICopy.Run');
end;

procedure TDLCrReceiverCstCaptureTest.R5Receiver;
begin
  Want('r5.rcv', '(O as TInner)');
end;

procedure TDLCrReceiverCstCaptureTest.R5Bound;
begin
  Want('r5.bound', 'uRecvCst.TInner.L');
end;

procedure TDLCrReceiverCstCaptureTest.H1Receiver;
begin
  Want('h1.rcv', 'TInner(O)');
end;

procedure TDLCrReceiverCstCaptureTest.H1Bound;
begin
  Want('h1.bound', 'uRecvCst.TInner.L');
end;

procedure TDLCrReceiverCstCaptureTest.H2Receiver;
begin
  Want('h2.rcv', 'Twin(O)');
end;

procedure TDLCrReceiverCstCaptureTest.H2Bound;
begin
  Want('h2.bound', 'uRecvCst.TInner.L');
end;

procedure TDLCrReceiverCstCaptureTest.H3RefExists;
begin
  Want('h3.rcv', 'Nope(O)');
end;

procedure TDLCrReceiverCstCaptureTest.H3NoBinding;
begin
  Want('h3.bound', '');
end;

procedure TDLCrReceiverCstCaptureTest.N1Receiver;
begin
  Want('n1k.rcv', 'Undeclared.Mk(''x'')');
end;

procedure TDLCrReceiverCstCaptureTest.N1KNoBinding;
begin
  Want('n1k.bound', '');
end;

procedure TDLCrReceiverCstCaptureTest.N1MkNoBinding;
begin
  Want('n1m.bound', '');
end;

procedure TDLCrReceiverCstCaptureTest.N2NoBinding;
begin
  Want('n2.bound', '');
end;

procedure TDLCrReceiverCstCaptureTest.N3Receiver;
begin
  Want('n3.rcv', '');
end;

procedure TDLCrReceiverCstCaptureTest.N3NoBinding;
begin
  Want('n3.bound', '');
end;

procedure TDLCrReceiverCstCaptureTest.NoMalformedReceivers;
begin
  Assert.AreEqual('', FBad);
end;

procedure TDLCrReceiverCstCaptureTest.SecondResolveIdempotent;
begin
  Assert.IsTrue(FIdempotent, 'a second resolve changed a receiver or an edge');
end;

procedure TDLCrReceiverCstCaptureTest.StaleSourceKeepsReceiverText;
begin
  Assert.IsTrue(FStaleKeeps, 'a receiver text changed in a shifted source');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrReceiverCstCaptureTest);

end.
