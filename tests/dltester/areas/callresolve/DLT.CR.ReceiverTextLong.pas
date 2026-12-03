unit DLT.CR.ReceiverTextLong;

/// <summary>refs.receiver_text of a long chain (T-11): a 12-link chain (over the old 512-char cap) is stored
/// whole, an 80-link chain past the cap is the sentinel (?), a typed 60-link chain still binds, and the
/// three implied for-in refs of a 4 KB iterable share one cap; no long chain ever binds as a bare call.</summary>
/// <remarks>Twin of tests\callresolve\run_receiver_text_long.ps1 (19 checks -> 19 tests, same
/// expectations; fixtures\rcvlong). Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json;

type
  /// <summary>run_receiver_text_long.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrReceiverTextLongTest = class
  strict private
    FWork: string;
    FDb: string;
    FIndexExit: Integer;
    FLines: TArray<string>;
    FChain12: string;
    FR7: TDLSqlResult;
    function LineOf(const pNeedle: string; pNth: Integer = 1): Integer;
    procedure RefAt(pLine: Integer; const pName, pKind: string; out pRcv, pQ, pEdge: string);
  public
    /// <summary>Indexes the fixture once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>fixture statements located.</summary>
    [Test] procedure StatementsLocated;
    /// <summary>the 12-link chain is longer than the old 512 cap.</summary>
    [Test] procedure Chain12ExceedsOldCap;
    /// <summary>R1 12-link .MCall: receiver_text is the whole chain.</summary>
    [Test] procedure R1ReceiverTextWholeChain;
    /// <summary>R1 12-link .MCall: not bound to uRlG.MCall.</summary>
    [Test] procedure R1NotBoundToGlobal;
    /// <summary>R2 12-link .MLen: receiver_text recorded.</summary>
    [Test] procedure R2ReceiverTextRecorded;
    /// <summary>R2 12-link .MLen: not bound to uRlG.MLen.</summary>
    [Test] procedure R2NotBoundToGlobal;
    /// <summary>R3 12-link [1]: the index-access ref carries the chain.</summary>
    [Test] procedure R3IndexAccessCarriesChain;
    /// <summary>R4 80-link .MLen past the cap: receiver_text is the (?) sentinel.</summary>
    [Test] procedure R4PastCapIsSentinel;
    /// <summary>R4 80-link .MLen: not bound to uRlG.MLen.</summary>
    [Test] procedure R4NotBoundToGlobal;
    /// <summary>R5 chain ending in .Replace(..).MCall: receiver_text is the whole chain.</summary>
    [Test] procedure R5ReceiverTextWholeChain;
    /// <summary>R6 typed long chain: receiver_text is the whole chain.</summary>
    [Test] procedure R6TypedChainReceiverText;
    /// <summary>R6 typed long chain: Foo binds uRlN.TNode.Foo (ref and edge).</summary>
    [Test] procedure R6TypedChainBinds;
    /// <summary>PC1 bare N := MLen -> uRlG.MLen, no receiver.</summary>
    [Test] procedure Pc1BareReadBinds;
    /// <summary>PC2 short chain receiver_text is S.Replace('a','b').</summary>
    [Test] procedure Pc2ShortChainReceiverText;
    /// <summary>PC2 short chain head check.</summary>
    [Test] procedure Pc2ChainHeadCheck;
    /// <summary>R7 the iterable fits the cap, but iterable.GetEnumerator() does not.</summary>
    [Test] procedure R7IterableFitsCapEnumeratorDoesNot;
    /// <summary>R7 three implied for-in refs found.</summary>
    [Test] procedure R7ThreeImpliedRefs;
    /// <summary>R7 one cap: GetEnumerator, MoveNext and Current all carry the (?) sentinel.</summary>
    [Test] procedure R7OneCapSentinel;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Math,
  DLT.CR,
  DLT.Engine,
  DLT.WorkDir;

const
  OLD_CAP = 512;
  CHAIN_LINKS = 12;
  TYPED_LINKS = 60;
  ITER_CAP = 4096;
  ITER_ARG_LEN = 4085;
  LINK = '.Replace(''@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@'',''abcdefghijkl'')';

function TDLCrReceiverTextLongTest.LineOf(const pNeedle: string; pNth: Integer): Integer;
begin
  var Seen: Integer:= 0;
  Result:= -1;
  for var I: Integer:= 0 to High(FLines) do
    if FLines[I].Trim = pNeedle then
    begin
      Inc(Seen);
      if Seen = pNth then
        Exit(I + 1);
    end;
end;

procedure TDLCrReceiverTextLongTest.RefAt(pLine: Integer; const pName, pKind: string; out pRcv, pQ, pEdge: string);
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork,
    'SELECT ifnull(r.receiver_text, '''') AS rcv, ifnull(s.qualified_name, '''') AS q, ifnull(e.qualified_name, '''') AS eq ' +
    'FROM refs r LEFT JOIN symbols s ON s.id = r.symbol_id LEFT JOIN call_edges ce ON ce.ref_id = r.id ' +
    'LEFT JOIN symbols e ON e.id = ce.target_symbol_id ' +
    'WHERE r.start_line = ' + IntToStr(pLine) + ' AND r.name_text = ''' + pName + ''' AND r.kind = ''' + pKind + '''');
  if R.RowCount <> 1 then
  begin
    pRcv:= '<' + IntToStr(R.RowCount) + ' refs>';
    pQ:= '';
    pEdge:= '';
    Exit;
  end;
  pRcv:= R.Cell(0, 'rcv');
  pQ:= R.Cell(0, 'q');
  pEdge:= R.Cell(0, 'eq');
end;

procedure TDLCrReceiverTextLongTest.SetupFixture;
begin
  var Src: string;
  FWork:= TCR.Stage('rcvlong', ['rcvlong\System.pas', 'rcvlong\uRl.pas', 'rcvlong\uRlG.pas', 'rcvlong\uRlN.pas'], Src);
  FDb:= TPath.Combine(FWork, 'rcvlong.sqlite');
  FIndexExit:= TCR.Index(Src, FDb, FWork).ExitCode;
  FLines:= TFile.ReadAllLines(TPath.Combine(Src, 'uRl.pas'));
  FChain12:= 'S';
  for var I: Integer:= 1 to CHAIN_LINKS do
    FChain12:= FChain12 + LINK;  // dl:ok concat-in-loop@506b -- REVIEWED 2026-12-03 DTEST1a-3: short test-side string, a handful of iterations
  { R7: a for-in over an iterable that fits the 4096 cap, so <iterable>.GetEnumerator() does not. }
  var Dir7: string:= TPath.Combine(FWork, 'forin7');
  TDirectory.CreateDirectory(Dir7);
  var Iter7: string:= 'F(''' + StringOfChar('a', ITER_ARG_LEN) + ''')';
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Dir7, 'uFi7.pas'),
    'unit uFi7;'#13#10'interface'#13#10'function F(const pS: string): TArray<string>;'#13#10'procedure Run;'#13#10 +
    'implementation'#13#10'function F(const pS: string): TArray<string>;'#13#10'begin'#13#10'  Result := [pS];'#13#10'end;'#13#10 +
    'procedure Run;'#13#10'var'#13#10'  S: string;'#13#10'begin'#13#10'  for S in ' + Iter7 + ' do'#13#10'    ;'#13#10'end;'#13#10'end.'#13#10);
  var Db7: string:= TPath.Combine(FWork, 'forin7.sqlite');
  TCR.Index(Dir7, Db7, FWork);
  FR7:= TCR.Sql(Db7, FWork,
    'SELECT r.name_text AS n, ifnull(r.receiver_text, '''') AS rcv FROM refs r ' +
    'WHERE r.name_text IN (''GetEnumerator'', ''MoveNext'', ''Current'') ORDER BY r.name_text');
end;

procedure TDLCrReceiverTextLongTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrReceiverTextLongTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIndexExit, 'index exit code');
end;

procedure TDLCrReceiverTextLongTest.StatementsLocated;
begin
  Assert.IsTrue(LineOf('.MCall(''chain'');') <> -1, 'r1');
  Assert.IsTrue(LineOf('.MLen;', 1) <> -1, 'r2');
  Assert.IsTrue(LineOf('[1];') <> -1, 'r3');
  Assert.IsTrue(LineOf('.MLen;', 2) <> -1, 'r4');
  Assert.IsTrue(LineOf('.Replace(''x'', ''y'').MCall(''tail'');') <> -1, 'r5');
  Assert.IsTrue(LineOf('N := MLen;') <> -1, 'p1');
  Assert.IsTrue(LineOf('.MCall(''short'');') <> -1, 'p2');
end;

procedure TDLCrReceiverTextLongTest.Chain12ExceedsOldCap;
begin
  Assert.IsTrue(Length(FChain12) > OLD_CAP, 'len=' + IntToStr(Length(FChain12)));
end;

procedure TDLCrReceiverTextLongTest.R1ReceiverTextWholeChain;
begin
  var A, B, C: string;
  RefAt(LineOf('.MCall(''chain'');'), 'MCall', 'call', A, B, C);
  Assert.IsTrue(A = FChain12, 'len=' + IntToStr(Length(A)));
end;

procedure TDLCrReceiverTextLongTest.R1NotBoundToGlobal;
begin
  var A, B, C: string;
  RefAt(LineOf('.MCall(''chain'');'), 'MCall', 'call', A, B, C);
  Assert.IsFalse((B + C).Contains('uRlG.'), B + '|' + C);
end;

procedure TDLCrReceiverTextLongTest.R2ReceiverTextRecorded;
begin
  var A, B, C: string;
  RefAt(LineOf('.MLen;', 1), 'MLen', 'member-access', A, B, C);
  Assert.IsTrue(A = FChain12, 'len=' + IntToStr(Length(A)));
end;

procedure TDLCrReceiverTextLongTest.R2NotBoundToGlobal;
begin
  var A, B, C: string;
  RefAt(LineOf('.MLen;', 1), 'MLen', 'member-access', A, B, C);
  Assert.IsFalse((B + C).Contains('uRlG.'), B + '|' + C);
end;

procedure TDLCrReceiverTextLongTest.R3IndexAccessCarriesChain;
begin
  var A, B, C: string;
  RefAt(LineOf('[1];'), '[]', 'index-access', A, B, C);
  Assert.IsTrue(A = FChain12, 'rcv=' + A.Substring(0, Min(40, Length(A))));  // dl:ok large-magic-number@26d1,magic-literal@26d1 -- REVIEWED 2026-12-03 DTEST1a-3: cap or expected value of the old runner check, a test fixture value
end;

procedure TDLCrReceiverTextLongTest.R4PastCapIsSentinel;
begin
  var A, B, C: string;
  RefAt(LineOf('.MLen;', 2), 'MLen', 'member-access', A, B, C);
  Assert.IsTrue(A = '(?)', 'rcv=' + A.Substring(0, Min(40, Length(A))));  // dl:ok large-magic-number@2e1f,magic-literal@2e1f -- REVIEWED 2026-12-03 DTEST1a-3: cap or expected value of the old runner check, a test fixture value
end;

procedure TDLCrReceiverTextLongTest.R4NotBoundToGlobal;
begin
  var A, B, C: string;
  RefAt(LineOf('.MLen;', 2), 'MLen', 'member-access', A, B, C);
  Assert.IsFalse((B + C).Contains('uRlG.'), B + '|' + C);
end;

procedure TDLCrReceiverTextLongTest.R5ReceiverTextWholeChain;
begin
  var A, B, C: string;
  RefAt(LineOf('.Replace(''x'', ''y'').MCall(''tail'');'), 'MCall', 'call', A, B, C);
  Assert.IsTrue(A = FChain12 + '.Replace(''x'',''y'')', 'len=' + IntToStr(Length(A)) + ' rcv=' + A.Substring(0, Min(40, Length(A))));  // dl:ok large-magic-number@2fe2,magic-literal@2fe2 -- REVIEWED 2026-12-03 DTEST1a-3: cap or expected value of the old runner check, a test fixture value
end;

procedure TDLCrReceiverTextLongTest.R6TypedChainReceiverText;
begin
  var Want: string:= 'N.Next';
  for var I: Integer:= 1 to TYPED_LINKS do
    Want:= Want + '.Self2.Next';  // dl:ok concat-in-loop@0580 -- REVIEWED 2026-12-03 DTEST1a-3: short test-side string, a handful of iterations
  Want:= Want + '.Self2';
  var A, B, C: string;
  RefAt(LineOf('.Self2.Foo;'), 'Foo', 'call', A, B, C);
  Assert.IsTrue(A = Want, 'len=' + IntToStr(Length(A)));
end;

procedure TDLCrReceiverTextLongTest.R6TypedChainBinds;
begin
  var A, B, C: string;
  RefAt(LineOf('.Self2.Foo;'), 'Foo', 'call', A, B, C);
  Assert.IsTrue((B = 'uRlN.TNode.Foo') and (C = 'uRlN.TNode.Foo'), B + '|' + C);
end;

procedure TDLCrReceiverTextLongTest.Pc1BareReadBinds;
begin
  var A, B, C: string;
  RefAt(LineOf('N := MLen;'), 'MLen', 'read', A, B, C);
  Assert.IsTrue((B = 'uRlG.MLen') and (A = ''), B + '|' + C + '|rcv=' + A);
end;

procedure TDLCrReceiverTextLongTest.Pc2ShortChainReceiverText;
begin
  var A, B, C: string;
  RefAt(LineOf('.MCall(''short'');'), 'MCall', 'call', A, B, C);
  Assert.IsTrue(A = 'S.Replace(''a'',''b'')', 'rcv=' + A);
end;

procedure TDLCrReceiverTextLongTest.Pc2ChainHeadCheck;
begin
  Assert.IsTrue(FChain12.StartsWith('S' + LINK), 'head');
end;

procedure TDLCrReceiverTextLongTest.R7IterableFitsCapEnumeratorDoesNot;
begin
  var Iter: string:= 'F(''' + StringOfChar('a', ITER_ARG_LEN) + ''')';
  Assert.IsTrue((Length(Iter) <= ITER_CAP) and (Length(Iter + '.GetEnumerator()') > ITER_CAP), 'len=' + IntToStr(Length(Iter)));
end;

procedure TDLCrReceiverTextLongTest.R7ThreeImpliedRefs;
begin
  var R: TDLSqlResult:= FR7;
  Assert.AreEqual(3, R.RowCount, 'n');
end;

procedure TDLCrReceiverTextLongTest.R7OneCapSentinel;
begin
  var R: TDLSqlResult:= FR7;
  Assert.IsTrue(R.RowCount > 0, 'positive control: rows were read');
  for var I: Integer:= 0 to R.RowCount - 1 do
    Assert.IsTrue(R.Cell(I, 'rcv') = '(?)', R.Cell(I, 'n') + '=' + IntToStr(Length(R.Cell(I, 'rcv'))));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrReceiverTextLongTest);

end.
