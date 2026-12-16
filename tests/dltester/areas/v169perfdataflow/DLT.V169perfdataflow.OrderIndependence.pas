unit DLT.V169perfdataflow.OrderIndependence;

/// <summary>Tests of 1.69 lane PERF-DATAFLOW3: the data_flows rows the indexer writes do not depend on the
/// order TDataFlowSolver visits the CFG blocks in.</summary>
/// <remarks>Two order dependences reached the index before this lane. (1) DF_ROW_CAP kept the FIRST 4000 rows
/// a routine emitted, and the emission order follows the source-token numbering, which is first-VISIT order:
/// which rows of an over-cap routine survived followed the sweep order. (2) The 1.69 PARAMCHAIN-LOCAL gate (a
/// member of a local is a 'ref' source only while the local MAY hold a parameter) added the ref token to the
/// MUST set as well, so a larger input gave a larger MUST set -- a non-monotone transfer. A loop then kept the
/// intersection with a stale first-visit value and the fixpoint depended on the order (cond 0 under reverse
/// postorder, 1 under index order; the reverse index order did not terminate on uPumpJournal.pas).
/// The fixture indexes the same sources under the three TDataFlowSweep orders (GDataFlowSweep, the white-box
/// seam -- in-process engine only) plus a second reverse-postorder run, and compares every data_flows row in
/// rowid order. Category v169perfdataflow.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Same sources, three solver sweep orders and a repeat run: identical data_flows.</summary>
  [TestFixture]
  [Category('v169perfdataflow')]
  TDLV169OrderIndependenceTest = class
  strict private
    FDir: string;
    FInProc: Boolean;
    FDump: array[0..3] of string;
    FErr: string;
  public
    /// <summary>Writes the three fixture units and indexes them four times: reverse postorder, index order,
    /// reverse index order, reverse postorder again (each into its own DB).</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Restores the production sweep order and deletes the scratch directory.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The same DB indexed twice (reverse postorder both times) gives byte-identical data_flows rows,
    /// in the same rowid order.</summary>
    [Test] procedure D1_SameOrderTwiceIdentical;
    /// <summary>Index order gives the same rows as reverse postorder: the MUST answer of a local read through
    /// a gated member (uOrderMin.F, uPumpJournal.PumpTableJournaled) and the rows an over-cap routine keeps
    /// (uOrderCap.Cap) do not follow the visit order.</summary>
    [Test] procedure D2_IndexOrderIdentical;
    /// <summary>The adversarial reverse index order terminates and gives the same rows as reverse postorder.</summary>
    [Test] procedure D3_ReverseIndexOrderIdentical;
    /// <summary>Positive control: the dumps are not empty, the cap routine did reach DF_ROW_CAP (so D2 / D3
    /// compare a capped routine) and the gated row of uOrderMin.F is a MUST row (cond 0).</summary>
    [Test] procedure D4_FixturesExerciseCapAndGate;
  end;

implementation

uses
  DLT.WorkDir,
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  DRagLint.Analysis.DataFlow,
  DLT.Paths,
  DLT.Engine;

const
  /// <summary>Call arms of the generated cap routine and the sinks after its loop: SINKS * ARMS rows of one
  /// kind, over DF_ROW_CAP (4000), so the cap decides which rows stay.</summary>
  ARMS = 70;
  SINKS = 70;
  /// <summary>DF_ROW_CAP (DRagLint.Core.Model); the test units do not link the model unit for one constant.</summary>
  CAP_ROWS = 4000;
  PUMP_FIXTURE = 'tests\lint-project\perf-dataflow\uPumpJournal.pas';
  DUMP_QUERY = 'SELECT symbol_id, owner_id, dst_kind, dst_line, dst_col, dst_index, dst_name, dst_receiver, ' +
    'src_kind, src_index, src_line, src_col, src_name, via_local, cond, val_class FROM data_flows ORDER BY rowid';
  /// <summary>The gated row of uOrderMin.F: `VStart := VMark.RowsTotal` (line 36) reaching Use (line 40).</summary>
  MIN_GATE_QUERY = 'SELECT cond FROM data_flows WHERE dst_kind = ''arg'' AND dst_line = 40 AND src_kind = ''ref'' ' +
    'AND src_line = 36 AND src_name = ''RowsTotal'' AND val_class = ''int''';

{ uOrderMin: the smallest routine whose fixpoint followed the visit order. VMark may hold the parameter pResume
  only on the THEN path, so the gate of `VMark.RowsTotal` is false on a first visit that has seen the ELSE path
  alone; the loop after it kept that stale MUST value under index order. }
function MinUnit: string;
begin
  Result:=
    'unit uOrderMin;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TRec = record'#13#10 +
    '    Batch: Integer;'#13#10'    RowsTotal: Int64;'#13#10'  end;'#13#10'  TJ = record'#13#10 +
    '    Begun: Boolean;'#13#10'    Last: TRec;'#13#10'  end;'#13#10'  ISrc = interface'#13#10 +
    '    function ReadBatch(pN: Integer): Boolean;'#13#10'    function CloseTable: Int64;'#13#10'  end;'#13#10#13#10 +
    'function F(const pSource: ISrc; pN: Integer; const pResume: TJ): Int64;'#13#10 +
    'procedure Use(pV: Int64);'#13#10#13#10'implementation'#13#10#13#10'procedure Use(pV: Int64);'#13#10 +
    'begin'#13#10'end;'#13#10#13#10 +
    'function F(const pSource: ISrc; pN: Integer; const pResume: TJ): Int64;'#13#10'var'#13#10 +
    '  VMark: TRec;'#13#10'  VStart: Int64;'#13#10'begin'#13#10 +
    '  VMark := Default(TRec);'#13#10 +                  { line 33 }
    '  if pResume.Begun then'#13#10 +
    '    VMark := pResume.Last;'#13#10 +
    '  VStart := VMark.RowsTotal;'#13#10 +               { line 36 }
    '  while pSource.ReadBatch(pN) do'#13#10 +
    '    Inc(VMark.Batch);'#13#10 +
    '  Result := VStart + pSource.CloseTable;'#13#10 +
    '  Use(Result);'#13#10 +                             { line 40 }
    'end;'#13#10#13#10'end.'#13#10;
end;

{ uOrderCap: a loop around an ARMS-arm else-if chain, each arm appending one call result to S, then SINKS
  calls taking S. Every call result is a source token numbered when its arm is first visited, so the
  emission order of the SINKS * ARMS argument rows -- and, before PERF-DATAFLOW3, which of them the cap
  kept -- followed the sweep order. }
function CapUnit: string;
var
  SB: TStringBuilder;
  I: Integer;
begin
  SB:= TStringBuilder.Create;
  try
    SB.Append('unit uOrderCap;'#13#10#13#10'interface'#13#10#13#10);
    for I:= 0 to ARMS - 1 do SB.Append('function A').Append(I).Append(': string;'#13#10);
    for I:= 0 to SINKS - 1 do SB.Append('procedure K').Append(I).Append('(const pS: string);'#13#10);
    SB.Append('procedure Cap(pN: Integer);'#13#10#13#10'implementation'#13#10#13#10);
    for I:= 0 to ARMS - 1 do SB.Append('function A').Append(I).Append(': string;'#13#10'begin'#13#10 +
      '  Result:= '''';'#13#10'end;'#13#10#13#10);
    for I:= 0 to SINKS - 1 do SB.Append('procedure K').Append(I).Append('(const pS: string);'#13#10 +
      'begin'#13#10'end;'#13#10#13#10);
    SB.Append('procedure Cap(pN: Integer);'#13#10'var'#13#10'  I: Integer;'#13#10'  S: string;'#13#10 +
      'begin'#13#10'  S:= '''';'#13#10'  I:= 0;'#13#10'  while I < pN do'#13#10'  begin'#13#10);
    for I:= 0 to ARMS - 1 do
    begin
      SB.Append(if I = 0 then '    if' else '    else if');
      SB.Append(' I = ').Append(I).Append(' then S:= S + A').Append(I).Append(#13#10);
    end;
    SB.Append('    ;'#13#10'    Inc(I);'#13#10'  end;'#13#10);
    for I:= 0 to SINKS - 1 do SB.Append('  K').Append(I).Append('(S);'#13#10);
    SB.Append('end;'#13#10#13#10'end.'#13#10);
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

{ Every value line of a text `sql` answer (between the dashes and the "n row(s)" footer), joined. }
function SqlDump(const pDb, pQuery, pWorkDir: string): string;
begin
  var R: TDLRunResult:= TDLEngine.Run(['sql', '--query', pQuery, '--db', pDb, '--limit', '0'], pWorkDir);
  var LLines: TArray<string>:= R.StdOut.Replace(#13, '').Split([#10]);
  var SB: TStringBuilder:= TStringBuilder.Create;
  try
    var LIn: Boolean:= False;
    for var LLine: string in LLines do
      if LLine.StartsWith('--') then LIn:= True
      else if LIn and LLine.Contains(' row(s) in ') then Break
      else if LIn then SB.Append(LLine).Append(#10);
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

procedure TDLV169OrderIndependenceTest.SetupFixture;
const
  ORDERS: array[0..3] of TDataFlowSweep = (dsReversePostorder, dsIndexOrder, dsReverseIndexOrder, dsReversePostorder);
begin
  FDir:= TDLWorkDir.New('v169dforder');
  FInProc:= TDLEngine.Mode = TDLEngineMode.emInProc;
  if not FInProc then Exit;
  var LSrc: string:= TPath.Combine(FDir, 'src');
  TDirectory.CreateDirectory(LSrc);
  TFile.WriteAllText(TPath.Combine(LSrc, 'uOrderMin.pas'), MinUnit, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(LSrc, 'uOrderCap.pas'), CapUnit, TEncoding.ASCII);
  TFile.Copy(TDLPaths.Repo(PUMP_FIXTURE), TPath.Combine(LSrc, 'uPumpJournal.pas'));
  try
    for var I: Integer:= 0 to High(ORDERS) do
    begin
      GDataFlowSweep:= ORDERS[I];
      var LDb: string:= TPath.Combine(FDir, Format('o%d.sqlite', [I]));
      var R: TDLRunResult:= TDLEngine.Run(['index', LSrc, '--db', LDb], FDir);
      FErr:= FErr + R.StdErr;  // dl:ok concat-in-loop@de0b -- REVIEWED 2026-12-15 v169 INT-ROLL5: four iterations (one per sweep order), a few lines of stderr each
      FDump[I]:= SqlDump(LDb, DUMP_QUERY, FDir);
    end;
  finally
    GDataFlowSweep:= dsReversePostorder;
  end;
end;

procedure TDLV169OrderIndependenceTest.TearDownFixture;
begin
  GDataFlowSweep:= dsReversePostorder;
  TDLWorkDir.Drop(FDir);
end;

procedure TDLV169OrderIndependenceTest.D1_SameOrderTwiceIdentical;
begin
  if not FInProc then
  begin
    Assert.Pass('SKIP: exe engine mode: the sweep-order seam lives in the child process');
    Exit;
  end;
  Assert.AreEqual(FDump[0], FDump[3], 'reverse postorder, run 1 vs run 2');
end;

{ The first differing line of two dumps, for a readable failure message. }
function FirstDiff(const A, B: string): string;
begin
  var LA: TArray<string>:= A.Split([#10]);
  var LB: TArray<string>:= B.Split([#10]);
  for var I: Integer:= 0 to High(LA) do
    if (I > High(LB)) or (LA[I] <> LB[I]) then
      Exit(Format('line %d: [%s] vs [%s] (rows %d vs %d)', [I + 1, LA[I], if I > High(LB) then '' else LB[I],
        Length(LA), Length(LB)]));
  Result:= Format('rows %d vs %d', [Length(LA), Length(LB)]);
end;

procedure TDLV169OrderIndependenceTest.D2_IndexOrderIdentical;
begin
  if not FInProc then
  begin
    Assert.Pass('SKIP: exe engine mode: the sweep-order seam lives in the child process');
    Exit;
  end;
  Assert.IsTrue(FDump[0] = FDump[1], 'reverse postorder vs index order: ' + FirstDiff(FDump[0], FDump[1]));
end;

procedure TDLV169OrderIndependenceTest.D3_ReverseIndexOrderIdentical;
begin
  if not FInProc then
  begin
    Assert.Pass('SKIP: exe engine mode: the sweep-order seam lives in the child process');
    Exit;
  end;
  Assert.IsTrue(FDump[0] = FDump[2], 'reverse postorder vs reverse index order: ' + FirstDiff(FDump[0], FDump[2]));
end;

procedure TDLV169OrderIndependenceTest.D4_FixturesExerciseCapAndGate;
begin
  if not FInProc then
  begin
    Assert.Pass('SKIP: exe engine mode: the sweep-order seam lives in the child process');
    Exit;
  end;
  Assert.IsTrue(Length(FDump[0]) > 0, 'no data_flows rows; engine said: ' + FErr);
  Assert.Contains(FErr, 'cap', 'uOrderCap.Cap must reach DF_ROW_CAP (' + IntToStr(CAP_ROWS) + '); engine said: ' + FErr);
  Assert.AreEqual('0', Trim(SqlDump(TPath.Combine(FDir, 'o0.sqlite'), MIN_GATE_QUERY, FDir)),
    'uOrderMin.F: VStart := VMark.RowsTotal MUST reach Use(Result)');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169OrderIndependenceTest);

end.
