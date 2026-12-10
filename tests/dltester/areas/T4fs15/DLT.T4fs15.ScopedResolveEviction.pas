unit DLT.T4fs15.ScopedResolveEviction;

/// <summary>Twin of run_scoped_resolve_eviction.ps1: a prune / eviction must not throw away the scoped call-resolve wholesale. Evicting a TYPE-declaring unit (uDoomed) takes the SCOPED pass and still drops the stale X.Ping edge (C1/C2); permissive (widening off) is still correct through the receiver-side closure (C2p) and only with DRAGLINT_NO_SCOPED_RECEIVER_CLOSURE=1 as well does the stale edge survive (C2h); `off` goes whole-DB on the type gate with an identical edge set (C2o); evicting a routines-only unit goes SCOPED with an edge set identical to the whole-DB oracle (C3/C4/C5).</summary>
/// <remarks>Twin of run_scoped_resolve_eviction.ps1, 23 checks 1:1. Nine-unit corpus per case (the 1-in-3 arithmetic is load-bearing), indexed, the victim deleted, uFill1.pas touched, indexed again with exactly the hatches of that case set (DRAGLINT_NO_SCOPED_RESOLVE, DRAGLINT_SCOPED_RESOLVE_REMOVALS, DRAGLINT_NO_SCOPED_RECEIVER_CLOSURE; cleared and restored around each spawn). Edge sets are read with the engine sql verb; -match and -eq are case-insensitive in PowerShell, so the twin's are too. Spawned private engine on scratch DBs. Category T4fs15.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_scoped_resolve_eviction.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs15')]
  TDLT4fs15ScopedResolveEvictionTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S15ScopedEvictCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4ds1.Common,
  DLT.TwinKit;

const
  FillerCount = 4;
  VarNoScoped = 'DRAGLINT_NO_SCOPED_RESOLVE';
  VarRemovals = 'DRAGLINT_SCOPED_RESOLVE_REMOVALS';
  VarNoClosure = 'DRAGLINT_NO_SCOPED_RECEIVER_CLOSURE';
  StaleEdge = 'uConsumer\.pas\|.*\|Ping\|';
  C1Gone = 'C1 the stale X.Ping edge is gone';
  C1Vac = 'C1 VACUITY: that same run still produced edges';
  C2Scoped = 'C2 it now takes the SCOPED pass';
  C2Type = 'C2 and it is NOT declining on the type gate any more';
  C2Latch = 'C2 and NOT on the old blunt eviction latch';
  C2Size = 'C2 and NOT on the 1-in-3 size limit (the fixture would be too small)';
  C2pScoped = 'C2p permissive still takes the SCOPED pass';
  C2pGone = 'C2p and WITHOUT the widening the stale X.Ping edge is STILL gone (150-RS2 (6) receiver-side scope)';
  C2pVac = 'C2p VACUITY: the permissive run still produced edges';
  C2hScoped = 'C2h permissive + hatch still takes the SCOPED pass';
  C2hSurvives = 'C2h with both closures off the stale X.Ping edge SURVIVES (the guard can fail)';
  C2hVac = 'C2h VACUITY: the hatch run still produced edges';
  C2hAlone = 'C2h hatch alone (widening on): the stale edge is still gone, same edges as C1';
  C2oWhole = 'C2o off goes WHOLE-DB';
  C2oGate = 'C2o and declines on the TYPE gate specifically';
  C2oRight = 'C2o and the whole-DB answer is still correct';
  C2oOracle = 'C2o ORACLE: widened and off produce IDENTICAL edge sets';
  C3Scoped = 'C3 the scoped pass is taken';
  C4Whole = 'C4 ORACLE: the whole-DB control really took the whole-DB path';
  C4Same = 'C4 scoped and whole-database edge sets are IDENTICAL';
  C5Whole = 'C5 the delta really removed the call to the evicted routine';
  C5Scoped = 'C5 and the scoped run agrees it is gone';
  VacAll = 'VACUITY: the runs produced edges at all';
  UBase = 'unit uBase;'#10#10'interface'#10#10'type'#10'  TBase = class'#10'  public'#10'    procedure Ping;'#10'  end;'#10#10'implementation'#10#10'procedure TBase.Ping;'#10'begin'#10'end;'#10#10'end.'#10;
  UDoomed = 'unit uDoomed;'#10#10'interface'#10#10'uses'#10'  uBase;'#10#10'type'#10'  TDoomed = class(TBase)'#10'  end;'#10#10'implementation'#10#10'end.'#10;
  UConsumer = 'unit uConsumer;'#10#10'interface'#10#10'uses'#10'  uDoomed;'#10#10'procedure Go;'#10#10'implementation'#10#10'procedure Go;'#10'var'#10'  X: TDoomed;'#10'begin'#10'  X := TDoomed.Create;'#10'  X.Ping;'#10'end;'#10#10'end.'#10;
  UProcsOnly = 'unit uProcsOnly;'#10#10'interface'#10#10'procedure LonelyHelper;'#10#10'implementation'#10#10'procedure LonelyHelper;'#10'begin'#10'end;'#10#10'end.'#10;
  UProcUser = 'unit uProcUser;'#10#10'interface'#10#10'uses'#10'  uProcsOnly;'#10#10'procedure UseIt;'#10#10'implementation'#10#10'procedure UseIt;'#10'begin'#10'  LonelyHelper;'#10'end;'#10#10'end.'#10;
  UFill = 'unit uFill%0:d;'#10#10'interface'#10#10'type'#10'  TFill%0:d = class'#10'  public'#10'    procedure Work%0:d;'#10'  end;'#10#10'procedure Drive%0:d;'#10#10'implementation'#10#10 +
    'procedure TFill%0:d.Work%0:d;'#10'begin'#10'end;'#10#10'procedure Drive%0:d;'#10'var'#10'  F: TFill%0:d;'#10'begin'#10'  F := TFill%0:d.Create;'#10'  F.Work%0:d;'#10'end;'#10#10'end.'#10;
  EdgeSql = 'SELECT f.path, r.start_line, r.start_col, r.name_text, COALESCE(s.qualified_name,''?''), COALESCE(e.confidence,''''), COALESCE(rt.qualified_name,''<NULL>'') ' +
    'FROM call_edges e JOIN refs r ON r.id = e.ref_id JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = e.target_symbol_id ' +
    'LEFT JOIN symbols rt ON rt.id = e.receiver_type_symbol_id ORDER BY f.path, r.start_line, r.start_col, r.name_text';

type
  TEvict = record
    Out: string;
    Edges: string;
  end;

procedure SetOrClear(const pName, pValue: string);
begin
  if pValue = '' then Winapi.Windows.SetEnvironmentVariable(PChar(pName), nil)
  else Winapi.Windows.SetEnvironmentVariable(PChar(pName), PChar(pValue));
end;

function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

function DumpEdges(pFx: TC4Fx; const pDb: string): string;
begin
  Result:= '';
  var R: TTwinRows:= TT4.Q(pFx, pDb, EdgeSql);
  for var Row: TArray<string> in R.Rows do
  begin
    var Cells: TArray<string>:= Copy(Row);
    Cells[0]:= TPath.GetFileName(Cells[0]);
    Result:= Result + (if Result = '' then '' else #10) + 'EDGE|' + string.Join('|', Cells);
  end;
end;

procedure BuildCorpus(pFx: TC4Fx; const pDir: string);
begin
  pFx.Put(pDir + '\uBase.pas', UBase);
  pFx.Put(pDir + '\uDoomed.pas', UDoomed);
  pFx.Put(pDir + '\uConsumer.pas', UConsumer);
  pFx.Put(pDir + '\uProcsOnly.pas', UProcsOnly);
  pFx.Put(pDir + '\uProcUser.pas', UProcUser);
  for var N: Integer:= 1 to FillerCount do
    pFx.Put(pDir + '\uFill' + IntToStr(N) + '.pas', Format(UFill, [N]));
end;

function RunEviction(pFx: TC4Fx; const pTag, pVictim, pNoScoped, pRemovals, pNoClosure: string): TEvict;
begin
  BuildCorpus(pFx, pTag);
  var Dir: string:= pFx.P(pTag);
  var Db: string:= TT4fDb.Guard(pFx.P(pTag + '.sqlite'));
  SetOrClear(VarNoScoped, '');
  SetOrClear(VarRemovals, '');
  SetOrClear(VarNoClosure, '');
  TT3.Go(pFx, ['index', Dir, '--db', Db]);
  TFile.Delete(TPath.Combine(Dir, pVictim));
  // One touched file, so the run records a write.
  TFile.SetLastWriteTime(TPath.Combine(Dir, 'uFill1.pas'), Now);
  SetOrClear(VarNoScoped, pNoScoped);
  SetOrClear(VarRemovals, pRemovals);
  SetOrClear(VarNoClosure, pNoClosure);
  try
    Result.Out:= TT3.Go(pFx, ['index', Dir, '--db', Db]).Both;
  finally
    SetOrClear(VarNoScoped, '');
    SetOrClear(VarRemovals, '');
    SetOrClear(VarNoClosure, '');
  end;
  Result.Edges:= DumpEdges(pFx, Db);
end;

function StartingLines(const pOut: string; const pPattern: string): string;
begin
  Result:= '';
  for var L: string in pOut.Replace(#13#10, #10).Split([#10]) do
    if Rx(L, pPattern) then Result:= Result + (if Result = '' then '' else ' / ') + L;
end;

procedure TDLT4fs15ScopedResolveEvictionTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs15-sre2');
  var Saved: TArray<string>:= [GetEnvironmentVariable(VarNoScoped), GetEnvironmentVariable(VarRemovals), GetEnvironmentVariable(VarNoClosure)];
  try
    // C1 / C2: evicting a TYPE-declaring unit
    var T: TEvict:= RunEviction(Fx, 'typed', 'uDoomed.pas', '', '', '');
    var Announce: string:= StartingLines(T.Out, 'resolve: calls\s+\.\.\. whole database because|starting (SCOPED|WHOLE-DB)');
    FRec.Add(C1Gone, not Rx(T.Edges, StaleEdge), 'edges:' + #10 + T.Edges);
    FRec.Add(C1Vac, Rx(T.Edges, 'EDGE\|'), 'the typed-eviction run produced NO edges at all');
    FRec.Add(C2Scoped, Rx(T.Out, 'starting SCOPED pass'), Announce);
    FRec.Add(C2Type, not (Rx(T.Out, 'withdrew the declared type name') or Rx(T.Out, 'changed the set of declared type names')), Announce);
    FRec.Add(C2Latch, not Rx(T.Out, 'pruned or evicted'), Announce);
    FRec.Add(C2Size, not Rx(T.Out, 'scoping limit'), Announce);

    // C2p: the polarity control
    var Tp: TEvict:= RunEviction(Fx, 'typed_perm', 'uDoomed.pas', '', 'permissive', '');
    FRec.Add(C2pScoped, Rx(Tp.Out, 'starting SCOPED pass'), StartingLines(Tp.Out, 'starting'));
    FRec.Add(C2pGone, not Rx(Tp.Edges, StaleEdge), 'RS2 (6) did not put Ping in scope:' + #10 + Tp.Edges);
    FRec.Add(C2pVac, Rx(Tp.Edges, 'EDGE\|'), 'the permissive run produced NO edges at all');

    // C2h: the widening's own polarity control
    var Th: TEvict:= RunEviction(Fx, 'typed_perm_noclose', 'uDoomed.pas', '', 'permissive', '1');
    FRec.Add(C2hScoped, Rx(Th.Out, 'starting SCOPED pass'), StartingLines(Th.Out, 'starting'));
    FRec.Add(C2hSurvives, Rx(Th.Edges, StaleEdge), 'the hatch did not open the channel:' + #10 + Th.Edges);
    FRec.Add(C2hVac, Rx(Th.Edges, 'EDGE\|'), 'the hatch run produced NO edges at all');
    var Tw: TEvict:= RunEviction(Fx, 'typed_noclose', 'uDoomed.pas', '', '', '1');
    FRec.Add(C2hAlone, (not Rx(Tw.Edges, StaleEdge)) and SameText(Tw.Edges, T.Edges), 'hatch-only:' + #10 + Tw.Edges + #10#10'C1:' + #10 + T.Edges);

    // C2o: the off switch
    var To_: TEvict:= RunEviction(Fx, 'typed_off', 'uDoomed.pas', '', 'off', '');
    FRec.Add(C2oWhole, Rx(To_.Out, 'starting WHOLE-DB pass'), StartingLines(To_.Out, 'starting'));
    FRec.Add(C2oGate, Rx(To_.Out, 'withdrew the declared type name') or Rx(To_.Out, 'changed the set of declared type names'), StartingLines(To_.Out, 'whole database because'));
    FRec.Add(C2oRight, not Rx(To_.Edges, StaleEdge), 'edges:' + #10 + To_.Edges);
    FRec.Add(C2oOracle, SameText(T.Edges, To_.Edges), 'widened:' + #10 + T.Edges + #10#10'off:' + #10 + To_.Edges);

    // C3 / C4 / C5: evicting a unit with NO type declaration
    var S: TEvict:= RunEviction(Fx, 'procs', 'uProcsOnly.pas', '', '', '');
    var W: TEvict:= RunEviction(Fx, 'procs_whole', 'uProcsOnly.pas', '1', '', '');
    FRec.Add(C3Scoped, Rx(S.Out, 'starting SCOPED pass'), StartingLines(S.Out, 'resolve: calls\s+(\.\.\. whole database because|starting)'));
    FRec.Add(C4Whole, Rx(W.Out, 'starting WHOLE-DB pass'), StartingLines(W.Out, 'starting'));
    FRec.Add(C4Same, SameText(S.Edges, W.Edges), 'scoped:' + #10 + S.Edges + #10#10'whole:' + #10 + W.Edges);
    FRec.Add(C5Whole, not Rx(W.Edges, 'LonelyHelper'), 'whole-db edges still name it:' + #10 + W.Edges);
    FRec.Add(C5Scoped, not Rx(S.Edges, 'LonelyHelper'), 'scoped edges still name it:' + #10 + S.Edges);
    FRec.Add(VacAll, Rx(S.Edges, 'EDGE\|') and Rx(W.Edges, 'EDGE\|'), 'both edge sets empty -- the fixture is measuring nothing');
  finally
    SetOrClear(VarNoScoped, Saved[0]);
    SetOrClear(VarRemovals, Saved[1]);
    SetOrClear(VarNoClosure, Saved[2]);
    Fx.Free;
  end;
end;

procedure TDLT4fs15ScopedResolveEvictionTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs15ScopedResolveEvictionTest.T1S15ScopedEvictCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S15ScopedEvictCheck', [C1Gone, C1Vac, C2Scoped, C2Type, C2Latch, C2Size, C2pScoped, C2pGone, C2pVac, C2hScoped, C2hSurvives, C2hVac, C2hAlone,
    C2oWhole, C2oGate, C2oRight, C2oOracle, C3Scoped, C4Whole, C4Same, C5Whole, C5Scoped, VacAll]);
  TDUnitX.RegisterTestFixture(TDLT4fs15ScopedResolveEvictionTest);

end.
