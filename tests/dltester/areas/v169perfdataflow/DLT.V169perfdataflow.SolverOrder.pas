unit DLT.V169perfdataflow.SolverOrder;

/// <summary>Tests of 1.69 lane PERF-DATAFLOW: TDataFlowSolver visits the blocks of a long else-if chain
/// inside a loop a bounded number of times, so the index-time data-flow walk of a ParseArgs-sized routine
/// is linear in its size, not quadratic.</summary>
/// <remarks>Before 1.69 the worklist was a FIFO queue seeded in block-index order. On a `while` loop around
/// an N-arm else-if chain every nested join block was re-visited once per arm that fed it, so one solve
/// made O(N^2) visits: DRagLint.CLI.ParseArgs (1123 CFG blocks) took 377k visits and 17 s, the synthetic
/// routine generated here (400 arms, ~1200 blocks) 524k visits and 14 s. The fix sweeps the blocks in
/// reverse postorder until no block is pending; the fixpoint is the same (a monotone framework has one
/// least fixpoint), only the visit count changes. The synthetic unit is generated into a scratch
/// directory, indexed once, and the process-wide solver counters (DataFlowStats) are read before and
/// after -- white-box, so the ratio check runs only when the engine is in-process (the default).
/// C4 pins the one under-cap row the order change flipped on the DL self-index (fixture
/// tests\lint-project\perf-dataflow\uPumpJournal.pas, PumpTableJournaled verbatim): the solver order is part of
/// the extractor contract (DataFlowSweepOrder remarks), so its deterministic answer is pinned here.
/// Category v169perfdataflow.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>A ParseArgs-sized routine: bounded solver visits per block, a wall-clock budget, and rows
  /// that prove the CFG solve (not the flow-insensitive fallback) ran.</summary>
  [TestFixture]
  [Category('v169perfdataflow')]
  TDLV169SolverOrderTest = class
  strict private
    FDir: string;
    FDb: string;
    FErr: string;
    FSeconds: Double;
    FBlocks: Int64;
    FVisits: Int64;
    FInProc: Boolean;
    FPumpDb: string;
  public
    /// <summary>Generates the synthetic unit, indexes it once and records the time and the solver
    /// counters of that run.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch directory.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The solves of the index run made at most MAX_VISITS_PER_BLOCK visits per CFG block
    /// (before 1.69: 434). In-process engine only; exe mode has no counters to read.</summary>
    [Test] procedure C1_VisitsPerBlockBounded;
    /// <summary>The index run finished within BUDGET_SECONDS (before 1.69: ~22 s).</summary>
    [Test] procedure C2_IndexWithinBudget;
    /// <summary>Positive control: the routine's CFG was solved (more than MIN_BLOCKS blocks, under the
    /// fallback cap) and wrote data_flows rows, so C1 / C2 cannot pass because the walk was skipped.</summary>
    [Test] procedure C3_FlowRowsWritten;
    /// <summary>The Format argument at the TABLE_DONE journal line of PumpTableJournaled gets VStart's
    /// RowsTotal source with cond = 0: VStart is assigned once, before the loop, and never again, so the
    /// value MUST reach. The pre-1.69 FIFO order answered cond = 1 (visit-order dependent MUST sets); the
    /// reverse-postorder sweep answers 0, deterministically. Pinned because the order is extractor contract.</summary>
    [Test] procedure C4_PumpJournalCondPinned;
  end;

implementation

uses
  DLT.WorkDir,
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Diagnostics,
  DRagLint.Analysis.DataFlow,
  DLT.Paths,
  DLT.Engine;

const
  /// <summary>Arms of the generated else-if chain: ~1200 CFG blocks, the size of DRagLint.CLI.ParseArgs.</summary>
  ARMS = 400;
  /// <summary>A reverse-postorder sweep visits each block once per loop-nesting level plus a final
  /// confirming sweep; one loop here, so 3 is the expected ceiling and 4 leaves room.</summary>
  MAX_VISITS_PER_BLOCK = 4;
  /// <summary>Wall-clock budget for indexing the one generated unit (1.69 fix: ~8 s, of which data flow 0.4 s; before: ~21 s).</summary>
  BUDGET_SECONDS = 15;
  /// <summary>The generated routine must reach the CFG solver: more blocks than this.</summary>
  MIN_BLOCKS = 1000;
  /// <summary>Fixture of C4 and its two pinned lines: `VStart := VMark.RowsTotal;` and the TABLE_DONE
  /// pJournal call.</summary>
  PUMP_FIXTURE = 'tests\lint-project\perf-dataflow\uPumpJournal.pas';
  PUMP_SRC_LINE = 131;
  PUMP_DST_LINE = 147;

{ The first value cell of a text `sql` answer (header, dashes, values, "n row(s)" footer); '' when none. }
function SqlCell(const pDb, pQuery, pWorkDir: string): string;
begin
  Result:= '';
  var R: TDLRunResult:= TDLEngine.Run(['sql', '--query', pQuery, '--db', pDb], pWorkDir);
  var LLines: TArray<string>:= R.StdOut.Replace(#13, '').Split([#10]);
  for var I: Integer:= 0 to High(LLines) - 1 do
    if LLines[I].StartsWith('--') then Exit(Trim(LLines[I + 1]));
end;

{ A unit with one function: a while loop over ParamStr around an ARMS-arm else-if chain, each arm
  storing the next argument into its own field of Result -- the shape of DRagLint.CLI.ParseArgs. }
function SyntheticUnit: string;
var
  SB: TStringBuilder;
  I: Integer;
begin
  SB:= TStringBuilder.Create;
  try
    SB.Append('unit uBigParse;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TOpts = record'#13#10);
    for I:= 0 to ARMS - 1 do SB.Append('    F').Append(I).Append(': string;'#13#10);
    SB.Append('  end;'#13#10#13#10'function ParseBig: TOpts;'#13#10#13#10'implementation'#13#10#13#10);
    SB.Append('uses'#13#10'  System.SysUtils;'#13#10#13#10'function ParseBig: TOpts;'#13#10'var'#13#10);
    SB.Append('  I: Integer;'#13#10'  A: string;'#13#10'begin'#13#10'  Result:= Default(TOpts);'#13#10);
    SB.Append('  I:= 1;'#13#10'  while I <= ParamCount do'#13#10'  begin'#13#10'    A:= ParamStr(I);'#13#10);
    for I:= 0 to ARMS - 1 do
    begin
      SB.Append(if I = 0 then '    if' else '    else if');
      SB.Append(' A = ''--f').Append(I).Append(''' then'#13#10'    begin'#13#10'      Inc(I);'#13#10);
      SB.Append('      Result.F').Append(I).Append(':= ParamStr(I);'#13#10'    end'#13#10);
    end;
    SB.Append('    else'#13#10'      raise Exception.Create(''bad flag '' + A);'#13#10'    Inc(I);'#13#10);
    SB.Append('  end;'#13#10'end;'#13#10#13#10'end.'#13#10);
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

procedure TDLV169SolverOrderTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v169perfdataflow');
  var LSrc: string:= TPath.Combine(FDir, 'src');
  TDirectory.CreateDirectory(LSrc);
  TFile.WriteAllText(TPath.Combine(LSrc, 'uBigParse.pas'), SyntheticUnit, TEncoding.ASCII);
  FDb:= TPath.Combine(FDir, 'big.sqlite');
  FInProc:= TDLEngine.Mode = TDLEngineMode.emInProc;
  var S0: TDataFlowStats:= DataFlowStats;
  var SW: TStopwatch:= TStopwatch.StartNew;
  var R: TDLRunResult:= TDLEngine.Run(['index', LSrc, '--db', FDb], FDir);
  FSeconds:= SW.Elapsed.TotalSeconds;
  var S1: TDataFlowStats:= DataFlowStats;
  FBlocks:= S1.Blocks - S0.Blocks;
  FVisits:= S1.Visits - S0.Visits;
  FErr:= R.StdErr;
  var LPump: string:= TPath.Combine(FDir, 'pump');
  TDirectory.CreateDirectory(LPump);
  TFile.Copy(TDLPaths.Repo(PUMP_FIXTURE), TPath.Combine(LPump, 'uPumpJournal.pas'));
  FPumpDb:= TPath.Combine(FDir, 'pump.sqlite');
  R:= TDLEngine.Run(['index', LPump, '--db', FPumpDb], FDir);
  FErr:= FErr + R.StdErr;
end;

procedure TDLV169SolverOrderTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

procedure TDLV169SolverOrderTest.C1_VisitsPerBlockBounded;
begin
  if not FInProc then
  begin
    Assert.Pass('exe engine mode: the solver counters live in the child process; C2 still times the run');
    Exit;
  end;
  Assert.IsTrue(FBlocks > MIN_BLOCKS, Format('solved blocks %d, expected > %d; engine said: %s',
    [FBlocks, MIN_BLOCKS, FErr], TFormatSettings.Invariant));
  Assert.IsTrue(FVisits <= FBlocks * MAX_VISITS_PER_BLOCK,
    Format('solver visits %d for %d blocks = %.1f per block, budget %d', [FVisits, FBlocks, FVisits / FBlocks,
    MAX_VISITS_PER_BLOCK], TFormatSettings.Invariant));
end;

procedure TDLV169SolverOrderTest.C2_IndexWithinBudget;
begin
  Assert.IsTrue(FSeconds < BUDGET_SECONDS, Format('index took %.1f s, budget %d s; engine said: %s',
    [FSeconds, BUDGET_SECONDS, FErr], TFormatSettings.Invariant));
end;

procedure TDLV169SolverOrderTest.C3_FlowRowsWritten;
begin
  Assert.DoesNotContain(FErr, 'flow-insensitive fallback', 'the routine must reach the CFG solver');
  var LCount: Integer:= StrToIntDef(SqlCell(FDb, 'SELECT COUNT(*) AS n FROM data_flows', FDir), -1);
  Assert.IsTrue(LCount >= ARMS, Format('data_flows rows %d, expected >= %d', [LCount, ARMS],
    TFormatSettings.Invariant));
end;

procedure TDLV169SolverOrderTest.C4_PumpJournalCondPinned;
begin
  var LQuery: string:= Format('SELECT cond FROM data_flows WHERE dst_kind = ''arg'' AND dst_line = %d AND dst_index = 1 ' +
    'AND src_kind = ''ref'' AND src_line = %d AND src_name = ''RowsTotal''', [PUMP_DST_LINE, PUMP_SRC_LINE],
    TFormatSettings.Invariant);
  Assert.AreEqual('0', SqlCell(FPumpDb, LQuery, FDir), 'cond of VStart.RowsTotal -> Format at the TABLE_DONE line; ' +
    'empty = the row is missing; engine said: ' + FErr);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169SolverOrderTest);

end.
