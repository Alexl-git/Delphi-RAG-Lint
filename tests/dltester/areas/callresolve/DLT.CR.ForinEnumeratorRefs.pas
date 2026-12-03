unit DLT.CR.ForinEnumeratorRefs;

/// <summary>`for X in B` emits GetEnumerator / MoveNext / Current refs that bind (class enumerators)
/// or resolve to the System intrinsic (array / string / set); find-deadcode and rename see them.</summary>
/// <remarks>Twin of tests\callresolve\run_forin_enumerator_refs.ps1 (19 checks -> 19 tests, same
/// expectations). The intrinsic-off control sets DRAGLINT_FORIN_INTRINSIC_OFF in this process for the
/// control index only. Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_forin_enumerator_refs.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrForinEnumeratorRefsTest = class
  strict private
    FWork: string;
    FCtlWork: string;
    FMain: string;
    FDb: string;
    FCtlDb: string;
    FExit: Integer;
    FCtlExit: Integer;
    FDead: string;
    FRename: string;
    FRenameCtl: string;
    function ForInRefs(const pDb, pWork, pUnit: string): TArray<TArray<string>>;
    function UnboundIn(const pDb, pWork, pUnit: string): Integer;
    function AmbiguousIn(const pDb, pWork, pUnit: string): Integer;
    function RenameOut(const pQName, pTo: string): string;
  public
    /// <summary>Indexes the main and control copies and runs find-deadcode and both renames once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops both scratch folders.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>index (intrinsic off) exits 0.</summary>
    [Test] procedure ControlIndexExitsZero;
    /// <summary>F1 three refs on `for X in B`.</summary>
    [Test] procedure F1ThreeRefs;
    /// <summary>F1 GetEnumerator -> uFiBag.TFiBag.GetEnumerator with an edge.</summary>
    [Test] procedure F1GetEnumeratorBinds;
    /// <summary>F1 MoveNext -> uFiBag.TFiBagEnum.MoveNext with an edge.</summary>
    [Test] procedure F1MoveNextBinds;
    /// <summary>F1 Current -> uFiBag.TFiBagEnum.Current with an edge.</summary>
    [Test] procedure F1CurrentBinds;
    /// <summary>F2 find-deadcode does not list uFiBag.TFiBagEnum.MoveNext.</summary>
    [Test] procedure F2MoveNextNotDead;
    /// <summary>F2 find-deadcode does not list uFiBag.TFiBagEnum.Current.</summary>
    [Test] procedure F2CurrentNotDead;
    /// <summary>F2 find-deadcode does not list uFiBag.TFiBag.GetEnumerator.</summary>
    [Test] procedure F2GetEnumeratorNotDead;
    /// <summary>PC2 find-deadcode lists uFiNone.TFiPlain.Unused.</summary>
    [Test] procedure PC2PlainUnusedListed;
    /// <summary>F3 12 for-in refs over array/string/set bind the intrinsic.</summary>
    [Test] procedure F3IntrinsicRefs;
    /// <summary>F3 uFiIntr: 0 unbound for-in refs.</summary>
    [Test] procedure F3NoUnbound;
    /// <summary>F3 uFiIntr: 0 ambiguous-calls rows.</summary>
    [Test] procedure F3NoAmbiguous;
    /// <summary>PC3 intrinsic off: uFiIntr 12 unbound refs (+3 per loop).</summary>
    [Test] procedure PC3OffUnbound;
    /// <summary>PC3 intrinsic off: uFiIntr 8 ambiguous-calls rows (+2 calls per loop).</summary>
    [Test] procedure PC3OffAmbiguous;
    /// <summary>F4 `for X in P` (no GetEnumerator): 3 refs, all unbound.</summary>
    [Test] procedure F4PlainUnresolved;
    /// <summary>F5 rename GetEnumerator refused [for-in-site] at uFiUse.pas:11:12.</summary>
    [Test] procedure F5RenameRefusedForInSite;
    /// <summary>F5 nothing written.</summary>
    [Test] procedure F5NothingWritten;
    /// <summary>PC5 rename TFiPlain.Unused: no for-in-site refusal.</summary>
    [Test] procedure PC5PlainRenameNoForInRefusal;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.CR,
  DLT.CR.G1,
  DLT.Engine,
  DLT.Json,
  DLT.WorkDir;

const
  FORIN_NAMES = '(''GetEnumerator'',''MoveNext'',''Current'')';
  INTRINSIC_REFS = 12;
  AMBIGUOUS_OFF = 8;

function TDLCrForinEnumeratorRefsTest.ForInRefs(const pDb, pWork, pUnit: string): TArray<TArray<string>>;
begin
  var R: TDLSqlResult:= TCR.Sql(pDb, pWork,
    'SELECT r.name_text AS n, r.kind AS k, ifnull(r.receiver_text,'''') AS rcv, ifnull(s.qualified_name,'''') AS q, ' +
    'ifnull(r.external_target,'''') AS ext, ifnull(r.external_kind,'''') AS ek, ' +
    '(SELECT count(*) FROM call_edges ce WHERE ce.ref_id = r.id) AS edges ' +
    'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id ' +
    'WHERE r.name_text IN ' + FORIN_NAMES + ' AND f.path LIKE ''%\' + pUnit + ''' ORDER BY r.start_line, r.name_text');
  SetLength(Result, R.RowCount);
  for var I: Integer:= 0 to R.RowCount - 1 do
    Result[I]:= [R.Cell(I, 'n'), R.Cell(I, 'rcv'), R.Cell(I, 'q'), R.Cell(I, 'ext'), R.Cell(I, 'ek'), R.Cell(I, 'edges')];
end;

function TDLCrForinEnumeratorRefsTest.UnboundIn(const pDb, pWork, pUnit: string): Integer;
begin
  var R: TDLSqlResult:= TCR.Sql(pDb, pWork,
    'SELECT count(*) AS c FROM refs r JOIN files f ON f.id = r.file_id WHERE f.path LIKE ''%\' + pUnit +  // dl:ok sql-injection-concat@6940 -- REVIEWED 2026-12-03 DTEST1a-3: SQL text is built from test-controlled constants against a throwaway fixture DB, never user input
    ''' AND r.name_text IN ' + FORIN_NAMES + ' AND r.kind IN (''call'',''member-access'') AND r.symbol_id IS NULL ' +
    'AND ifnull(r.external_target,'''') = '''' AND NOT EXISTS (SELECT 1 FROM call_edges ce WHERE ce.ref_id = r.id)');
  Result:= StrToInt(R.Cell(0, 'c'));
end;

function TDLCrForinEnumeratorRefsTest.AmbiguousIn(const pDb, pWork, pUnit: string): Integer;
begin
  Result:= Length(TG1.LinesWith(TDLEngine.Run(['ambiguous-calls', '--db', pDb], pWork).Both, '(' + pUnit + ')'));
end;

function TDLCrForinEnumeratorRefsTest.RenameOut(const pQName, pTo: string): string;
begin
  Result:= TDLEngine.Run(['rename', '--kind', 'symbol', '--name', pQName, '--to', pTo, '--apply', '--no-compile',
    '--library-db', 'none', '--db', FDb], FWork).Both;
end;

procedure TDLCrForinEnumeratorRefsTest.SetupFixture;
begin
  FWork:= TG1.StageFolder('forin-main', 'forin', FMain);
  FDb:= TPath.Combine(FWork, 'forin.sqlite');
  FExit:= TCR.Index(FMain, FDb, FWork).ExitCode;
  var CtlSrc: string;
  FCtlWork:= TG1.StageFolder('forin-ctl', 'forin', CtlSrc);
  FCtlDb:= TPath.Combine(FCtlWork, 'forin.sqlite');
  SetEnvironmentVariable('DRAGLINT_FORIN_INTRINSIC_OFF', '1');
  try
    FCtlExit:= TCR.Index(CtlSrc, FCtlDb, FCtlWork).ExitCode;
  finally
    SetEnvironmentVariable('DRAGLINT_FORIN_INTRINSIC_OFF', nil);
  end;
  FDead:= TDLEngine.Run(['find-deadcode', '--db', FDb], FWork).Both;
  FRename:= RenameOut('uFiBag.TFiBag.GetEnumerator', 'GetEnum');
  FRenameCtl:= RenameOut('uFiNone.TFiPlain.Unused', 'Unused2');
end;

procedure TDLCrForinEnumeratorRefsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  TDLWorkDir.Drop(FCtlWork);
end;

procedure TDLCrForinEnumeratorRefsTest.IndexExitsZero;
begin
  Assert.IsTrue(FExit = 0, 'exit ' + FExit.ToString);
end;

procedure TDLCrForinEnumeratorRefsTest.ControlIndexExitsZero;
begin
  Assert.IsTrue(FCtlExit = 0, 'exit ' + FCtlExit.ToString);
end;

procedure TDLCrForinEnumeratorRefsTest.F1ThreeRefs;
begin
  var N: Integer:= 0;
  for var R: TArray<string> in ForInRefs(FDb, FWork, 'uFiUse.pas') do
    if (R[1] = 'B') or (R[1] = 'B.GetEnumerator()') then
      Inc(N);
  Assert.IsTrue(N = 3, 'got ' + N.ToString);  // dl:ok magic-literal@49f9 -- REVIEWED 2026-12-03 DTEST1a-3: expected count/index/limit of the old runner check, a test fixture value
end;

procedure TDLCrForinEnumeratorRefsTest.F1GetEnumeratorBinds;
begin
  var N: Integer:= 0;
  for var R: TArray<string> in ForInRefs(FDb, FWork, 'uFiUse.pas') do
    if ((R[1] = 'B') or (R[1] = 'B.GetEnumerator()')) and (R[0] = 'GetEnumerator') then
    begin
      Inc(N);
      Assert.IsTrue((R[2] = 'uFiBag.TFiBag.GetEnumerator') and (StrToInt(R[5]) >= 1), 'q=' + R[2] + ' edges=' + R[5]);
    end;
  Assert.IsTrue(N = 1, 'refs=' + N.ToString);
end;

procedure TDLCrForinEnumeratorRefsTest.F1MoveNextBinds;  // dl:ok duplicate-code@8527 -- REVIEWED 2026-12-03 DTEST1a-3: fixture/test scaffolding repeated per twin on purpose; each twin stays standalone like its old runner
begin
  var N: Integer:= 0;
  for var R: TArray<string> in ForInRefs(FDb, FWork, 'uFiUse.pas') do
    if ((R[1] = 'B') or (R[1] = 'B.GetEnumerator()')) and (R[0] = 'MoveNext') then
    begin
      Inc(N);
      Assert.IsTrue((R[2] = 'uFiBag.TFiBagEnum.MoveNext') and (StrToInt(R[5]) >= 1), 'q=' + R[2] + ' edges=' + R[5]);
    end;
  Assert.IsTrue(N = 1, 'refs=' + N.ToString);
end;

procedure TDLCrForinEnumeratorRefsTest.F1CurrentBinds;  // dl:ok duplicate-code@16a2 -- REVIEWED 2026-12-03 DTEST1a-3: fixture/test scaffolding repeated per twin on purpose; each twin stays standalone like its old runner
begin
  var N: Integer:= 0;
  for var R: TArray<string> in ForInRefs(FDb, FWork, 'uFiUse.pas') do
    if ((R[1] = 'B') or (R[1] = 'B.GetEnumerator()')) and (R[0] = 'Current') then
    begin
      Inc(N);
      Assert.IsTrue((R[2] = 'uFiBag.TFiBagEnum.Current') and (StrToInt(R[5]) >= 1), 'q=' + R[2] + ' edges=' + R[5]);
    end;
  Assert.IsTrue(N = 1, 'refs=' + N.ToString);
end;

procedure TDLCrForinEnumeratorRefsTest.F2MoveNextNotDead;
begin
  Assert.IsFalse(FDead.Contains('uFiBag.TFiBagEnum.MoveNext  ['), FDead);
end;

procedure TDLCrForinEnumeratorRefsTest.F2CurrentNotDead;
begin
  Assert.IsFalse(FDead.Contains('uFiBag.TFiBagEnum.Current  ['), FDead);
end;

procedure TDLCrForinEnumeratorRefsTest.F2GetEnumeratorNotDead;
begin
  Assert.IsFalse(FDead.Contains('uFiBag.TFiBag.GetEnumerator  ['), FDead);
end;

procedure TDLCrForinEnumeratorRefsTest.PC2PlainUnusedListed;
begin
  Assert.IsTrue(FDead.Contains('uFiNone.TFiPlain.Unused  ['), 'positive control: the dead-code scan runs');
end;

procedure TDLCrForinEnumeratorRefsTest.F3IntrinsicRefs;
begin
  var Rows: TArray<TArray<string>>:= ForInRefs(FDb, FWork, 'uFiIntr.pas');
  var Ok: Integer:= 0;
  for var R: TArray<string> in Rows do
    if (R[4] = 'intrinsic') and (R[2] = '') and (R[3] = 'System.@intrinsic.ForIn.' + R[0]) then
      Inc(Ok);
  Assert.IsTrue((Length(Rows) = INTRINSIC_REFS) and (Ok = INTRINSIC_REFS), 'refs=' + Length(Rows).ToString + ' intrinsic=' + Ok.ToString);
end;

procedure TDLCrForinEnumeratorRefsTest.F3NoUnbound;
begin
  var U: Integer:= UnboundIn(FDb, FWork, 'uFiIntr.pas');
  Assert.IsTrue(U = 0, 'got ' + U.ToString);
end;

procedure TDLCrForinEnumeratorRefsTest.F3NoAmbiguous;
begin
  var A: Integer:= AmbiguousIn(FDb, FWork, 'uFiIntr.pas');
  Assert.IsTrue(A = 0, 'got ' + A.ToString);
end;

procedure TDLCrForinEnumeratorRefsTest.PC3OffUnbound;
begin
  var U: Integer:= UnboundIn(FCtlDb, FCtlWork, 'uFiIntr.pas');
  Assert.IsTrue(U = INTRINSIC_REFS, 'got ' + U.ToString);
end;

procedure TDLCrForinEnumeratorRefsTest.PC3OffAmbiguous;
begin
  var A: Integer:= AmbiguousIn(FCtlDb, FCtlWork, 'uFiIntr.pas');
  Assert.IsTrue(A = AMBIGUOUS_OFF, 'got ' + A.ToString);
end;

procedure TDLCrForinEnumeratorRefsTest.F4PlainUnresolved;
begin
  var Rows: TArray<TArray<string>>:= ForInRefs(FDb, FWork, 'uFiNone.pas');
  var Unb: Integer:= 0;
  for var R: TArray<string> in Rows do
    if (R[2] = '') and (R[3] = '') and (StrToInt(R[5]) = 0) then
      Inc(Unb);
  Assert.IsTrue((Length(Rows) = 3) and (Unb = 3), 'refs=' + Length(Rows).ToString + ' unbound=' + Unb.ToString);  // dl:ok magic-literal@1928 -- REVIEWED 2026-12-03 DTEST1a-3: expected count/index/limit of the old runner check, a test fixture value
end;

procedure TDLCrForinEnumeratorRefsTest.F5RenameRefusedForInSite;
begin
  Assert.IsTrue(TRegEx.IsMatch(FRename, 'uFiUse\.pas:11:12: refused \[for-in-site\]'), FRename);
end;

procedure TDLCrForinEnumeratorRefsTest.F5NothingWritten;
begin
  Assert.IsTrue(TFile.ReadAllText(TPath.Combine(FMain, 'uFiBag.pas')).Contains('function GetEnumerator: TFiBagEnum;'),
    'uFiBag.pas was rewritten');
end;

procedure TDLCrForinEnumeratorRefsTest.PC5PlainRenameNoForInRefusal;
begin
  Assert.IsTrue((not FRenameCtl.Contains('for-in-site')) and FRenameCtl.Contains('refused [no-library]'), FRenameCtl);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrForinEnumeratorRefsTest);

end.
