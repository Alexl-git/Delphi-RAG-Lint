unit DLT.T4fs15.PurityStage;

/// <summary>Twin of run_purity_stage.ps1: the `purity` resolve stage end to end. Indexes the five fixtures of tests\autotest\fixtures\purity into a scratch DB and asserts per routine the effect_free / effect_summary / effect_witness triple the stage must write (spec acceptance numbers 1..28): the stage line, summaries and translation, the result through the function's own name (D12), the fixpoint, unbound calls and intrinsics, dispatch and member access, the local-table gate (a positive control that deletes the nested routine's local_var rows behind the engine's back), the per-file reindex restoring the columns, the no-change skip, and the stale-source control.</summary>
/// <remarks>Twin of run_purity_stage.ps1, 55 checks 1:1 (check id = the runner label). The verdict is read with the engine sql verb (positional JSON rows: no text-table cut needed; a missing row reads ef=-2, '&lt;norow&gt;' like the runner). The gate control deletes through the engine's own sqlite3.dll (TT4.Exec; `sql` is read-only) and counts the dropped rows as the difference of two counts. -eq / -match of the runner are case-insensitive, so SameText / roIgnoreCase here. Spawned private engine, scratch DB. Category T4fs15.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_purity_stage.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs15')]
  TDLT4fs15PurityStageTest = class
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
    procedure T1S15PurityStageCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.DateUtils,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4ds1.Common,
  DLT.TwinKit;

const
  Ids: array[0..54] of string = (
    '0. fixture indexed',
    '10. one stage: purity -- done in line',
    '15. the resolve: purity line carries unbound count and top names',
    '15. the top list names Trim, Free and SubString (the three unbound callees)',
    '7. the resolve: purity line carries the unlexable, stale, gated and pass counts (unlexable EXACTLY 1 -- see uEffects.UnlexableArgs)',
    '7. a directive inside a p0 callee argument list is UNLEXABLE: the caller is ? with the not-lexed witness',
    '7-control. an ordinary SetLength argument list still lexes (the routine stays proven)',
    '1. WriteGlobal = g, witness names GCounter',
    '1. caller of a g routine is 0',
    '2. FillOut = p0',
    '3. p0 through a local: proven',
    '4. p0 through a global: not proven, witness names FillOut, #0 and GCounter',
    '5. SetLength(LocalArr): proven',
    '5. SetLength(FBuffer): s',
    '6. locals+Result only: empty summary, proven',
    'field setter = s',
    'D12. free function assigning its own name: proven',
    'D12. method assigning its own name: proven',
    'D12. nested routine assigning the OUTER function''s name: o',
    'D12. the outer function, judged through Fill: proven',
    'D12-control. own-name write plus a global write: g, witness names GLast',
    '8. mutually recursive pair with no effect: both proven',
    '9. cycle reaching a global write: all three 0',
    '9. the witness is translated through the call chain',
    '10. self-loop terminates and is proven',
    '11. unbound Trim: 0, witness calls Trim (unbound)',
    '11. unbound value-receiver call names the receiver',
    '12. Exit/Length/Ord alone: proven',
    '13. Dispose: h',
    '14. New(LocalP) alone: proven',
    '16. virtual callee: 0',
    '17. AOther.FCount := 1 (bound member write on a parameter): p0, witness names FCount',
    '18. unbound member: 0',
    '19. with statement (the only blocker): 0, witness ^with',
    '20. inherited with the ancestor outside this DB: 0',
    '20-control. inherited with the ancestor IN this DB is judged by the callee: ancestor writes a global -> g',
    '20-control. inherited with a PROVEN ancestor in this DB: proven',
    'T2-ii. a local passed through Addr() escapes: FillOut(L) is not a local write',
    '22. ancestor field write is s, witness names TBase',
    '21/23. nested routine with an extracted local is judged (GCounter write -> g), NOT gated',
    '21b. the OUTER routine is not gated by the nested routine''s var block: judged through Inner -> g',
    '21. gate control precondition: exactly one local_var row was dropped',
    '21. --resolve-only runs the stage',
    '21. gate: var block + no local_var row -> unknown, witness says the local table is incomplete',
    '21. the resolve: purity line counts the gated routine',
    '28. after an incremental run every routine has a verdict again',
    '28. the stage ran on that run',
    '28. the re-parse restored the local_var row, so the gate no longer fires',
    'a no-change run SKIPS the stage and says so',
    'a no-change run prints no resolve: purity line',
    'R7. a routine in a file edited since indexing is ? with the stale witness',
    'R7. a routine in an UNCHANGED file keeps its verdict',
    'R7. the resolve: purity line counts one stale file',
    'R7. a real reindex of the edited file restores its verdict',
    'R7. and reports no stale file');
  NoRow = '<norow>';
  NoRowFree = -2;
  VerdictCols = 3;
  BumpSeconds = 5;
  StaleBumpSeconds = 20;
  NestedInner = 'uEffects.TThing.Nested.Inner';

type
  TVerdict = record
    Ef: Integer;
    Es: string;
    Ew: string;
  end;

  TScript = class
  strict private
    FFx: TC4Fx;
    FRec: TC4Rec;
    FDb: string;
    FNext: Integer;
    FSrc: string;
    function RunIndex(const pExtra: TArray<string>): string;
    function Verdict(const pQName: string): TVerdict;
    procedure C(pOk: Boolean; const pDetail: string = '');
  public
    constructor Create(pFx: TC4Fx; pRec: TC4Rec);
    procedure Run;
  end;

function Eq(const pA, pB: string): Boolean;
begin
  Result:= SameText(pA, pB);
end;

function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

function PurityLine(const pOut: string): string;
begin
  Result:= '';
  for var L: string in pOut.Replace(#13#10, #10).Split([#10]) do
    if Rx(L, '^\s*resolve: purity -- ') then Result:= Result + (if Result = '' then '' else #10) + L;
end;

function CountLines(const pOut, pPattern: string): Integer;
begin
  Result:= 0;
  for var L: string in pOut.Replace(#13#10, #10).Split([#10]) do
    if Rx(L, pPattern) then Inc(Result);
end;

constructor TScript.Create(pFx: TC4Fx; pRec: TC4Rec);
begin
  inherited Create;
  FFx:= pFx;
  FRec:= pRec;
end;

function TScript.RunIndex(const pExtra: TArray<string>): string;
begin
  var Args: TArray<string>:= ['index', FSrc, '--db', FDb] + pExtra;
  Result:= TT3.Go(FFx, Args).Both;
end;

function TScript.Verdict(const pQName: string): TVerdict;
begin
  Result.Ef:= NoRowFree;
  Result.Es:= NoRow;
  Result.Ew:= NoRow;
  var R: TTwinRows:= TT4.Q(FFx, FDb, 'SELECT ifnull(f.effect_free,-1), ifnull(f.effect_summary,''''), ifnull(f.effect_witness,'''') FROM symbols s JOIN symbol_facts f ON f.symbol_id=s.id WHERE s.qualified_name=''' + pQName + '''');  // dl:ok sql-injection-concat@2917 -- REVIEWED 2026-12-09 DTEST4F: pQName is a literal qualified name of this unit's own fixture, never input
  if (R.Count > 0) and (Length(R.Rows[0]) >= VerdictCols) then
  begin
    Result.Ef:= StrToIntDef(R.Rows[0][0], NoRowFree);
    Result.Es:= R.Rows[0][1];
    Result.Ew:= R.Rows[0][2];
  end;
end;

procedure TScript.C(pOk: Boolean; const pDetail: string);
begin
  FRec.Add(Ids[FNext], pOk, pDetail);
  Inc(FNext);
end;

procedure TScript.Run;  // dl:ok cyclomatic-complexity@06cc, cognitive-complexity@658c -- REVIEWED 2026-12-09 DTEST4F: one flat top-to-bottom script of the runner (55 independent checks in runner order); splitting it would scatter the order the labels are matched in; REVIEWED 2026-12-09 DTEST4F: same flat script as the cyclomatic marker: 55 independent checks in runner order, no nesting
begin
  FSrc:= FFx.P('src');
  FFx.CopyFixture('tests\autotest\fixtures\purity', 'src');
  FDb:= TT4fDb.Guard(FFx.P('s.sqlite'));
  var Out0: string:= RunIndex([]);
  C(TFile.Exists(FDb), FDb);

  // THE STAGE RAN
  C(CountLines(Out0, 'stage: purity -- done in') = 1);
  var Pl: string:= PurityLine(Out0);
  C(Rx(Pl, 'resolve: purity -- .*\d+ unbound call ref\(s\) \[top: '), Pl);
  C(Rx(Pl, 'trim \(1\)') and Rx(Pl, 'free \(1\)') and Rx(Pl, 'substring \(1\)'), Pl);
  C(Rx(Pl, '1 unlexable call\(s\)') and Rx(Pl, '0 stale file\(s\)') and Rx(Pl, '0 gated') and Rx(Pl, '\d+ pass\(es\)'), Pl);
  var V: TVerdict:= Verdict('uEffects.UnlexableArgs');
  C((V.Ef = 0) and Eq(V.Es, '?') and Eq(V.Ew, 'calls SetLength (argument list not lexed)'), V.Es + ' | ' + V.Ew);
  V:= Verdict('uEffects.TThing.GrowLocal');
  C(V.Ef = 1, V.Es + ' | ' + V.Ew);

  // SUMMARIES AND TRANSLATION (spec 3)
  V:= Verdict('uEffects.WriteGlobal');
  C((V.Ef = 0) and Eq(V.Es, 'g') and Eq(V.Ew, 'writes GCounter (non-local)'), V.Es + ' | ' + V.Ew);
  V:= Verdict('uEffects.CallsWriteGlobal');
  C((V.Ef = 0) and Rx(V.Es, 'g') and Eq(V.Ew, 'calls WriteGlobal (writes global state)'), V.Es + ' | ' + V.Ew);
  V:= Verdict('uEffects.FillOut');
  C((V.Ef = 0) and Eq(V.Es, 'p0') and Eq(V.Ew, 'writes through parameter #0 (AValue)'), V.Es + ' | ' + V.Ew);
  V:= Verdict('uEffects.CallsFillOutLocal');
  C(V.Ef = 1, V.Es + ' | ' + V.Ew);
  V:= Verdict('uEffects.CallsFillOutGlobal');
  C((V.Ef = 0) and Eq(V.Ew, 'writes through FillOut(#0 = GCounter, not classified)'), V.Ew);
  V:= Verdict('uEffects.TThing.GrowLocal');
  C(V.Ef = 1, V.Es + ' | ' + V.Ew);
  V:= Verdict('uEffects.TThing.GrowField');
  C((V.Ef = 0) and Eq(V.Es, 's') and Eq(V.Ew, 'writes through SetLength(#0 = FBuffer, a field)'), V.Es + ' | ' + V.Ew);
  V:= Verdict('uEffects.AddUp');
  C((V.Ef = 1) and Eq(V.Es, '') and Eq(V.Ew, ''), V.Es);
  V:= Verdict('uEffects.TThing.SetCount');
  C((V.Ef = 0) and Eq(V.Es, 's') and Eq(V.Ew, 'writes field FCount'), V.Es + ' | ' + V.Ew);

  // RESULT THROUGH THE FUNCTION'S OWN NAME (defect D12)
  V:= Verdict('uSelfName.Greater');
  C((V.Ef = 1) and Eq(V.Es, ''), V.Es + ' | ' + V.Ew);
  V:= Verdict('uSelfName.TCmp.IsBig');
  C((V.Ef = 1) and Eq(V.Es, ''), V.Es + ' | ' + V.Ew);
  { 2.8: the write leaves Fill (it is the outer function's result), though not OuterResult }
  V:= Verdict('uSelfName.OuterResult.Fill');
  C((V.Ef = 0) and Eq(V.Es, 'o'), V.Es + ' | ' + V.Ew);
  V:= Verdict('uSelfName.OuterResult');
  C((V.Ef = 1) and Eq(V.Es, ''), V.Es + ' | ' + V.Ew);
  V:= Verdict('uSelfName.WritesGlobalToo');
  C((V.Ef = 0) and Eq(V.Es, 'g') and Eq(V.Ew, 'writes GLast (non-local)'), V.Es + ' | ' + V.Ew);

  // FIXPOINT (spec 4)
  V:= Verdict('uCycle.IsEven');
  var W: TVerdict:= Verdict('uCycle.IsOdd');
  C((V.Ef = 1) and (W.Ef = 1), V.Ew + ' | ' + W.Ew);
  var A: TVerdict:= Verdict('uCycle.A1');
  var B: TVerdict:= Verdict('uCycle.B1');
  var Cc: TVerdict:= Verdict('uCycle.C1');
  var CycleZero: Boolean:= (A.Ef = 0) and (B.Ef = 0) and (Cc.Ef = 0);
  var CycleG: Boolean:= Eq(A.Es, 'g') and Eq(B.Es, 'g') and Eq(Cc.Es, 'g');
  C(CycleZero and CycleG, A.Es + '/' + B.Es + '/' + Cc.Es);
  C(Eq(Cc.Ew, 'writes GHit (non-local)') and Eq(B.Ew, 'calls C1 (writes global state)') and Eq(A.Ew, 'calls B1 (writes global state)'), A.Ew + ' | ' + B.Ew + ' | ' + Cc.Ew);
  V:= Verdict('uCycle.SelfLoop');
  C(V.Ef = 1, V.Ew);

  // UNBOUND AND INTRINSICS (spec 5)
  V:= Verdict('uUnbound.CallsTrim');
  C((V.Ef = 0) and Eq(V.Es, '?') and Eq(V.Ew, 'calls Trim (unbound)'), V.Es + ' | ' + V.Ew);
  V:= Verdict('uUnbound.CallsSubString');
  C((V.Ef = 0) and Eq(V.Ew, 'calls SubString (unbound; receiver S)'), V.Ew);
  V:= Verdict('uEffects.OnlyIntrinsics');
  C(V.Ef = 1, V.Ew);
  V:= Verdict('uEffects.FreeIt');
  C((V.Ef = 0) and Eq(V.Es, 'h') and Eq(V.Ew, 'calls Dispose (frees storage)'), V.Es + ' | ' + V.Ew);
  V:= Verdict('uEffects.NewLocal');
  C(V.Ef = 1, V.Ew);

  // DISPATCH AND MEMBER ACCESS (spec 6, 7)
  V:= Verdict('uEffects.TThing.CallsVirtual');
  C((V.Ef = 0) and Eq(V.Es, '?') and Eq(V.Ew, 'calls DoVirtual (virtual/interface dispatch)'), V.Es + ' | ' + V.Ew);
  V:= Verdict('uEffects.TThing.MemberWrite');
  C((V.Ef = 0) and Eq(V.Es, 'p0') and Eq(V.Ew, 'writes AOther.FCount (member)'), V.Es + ' | ' + V.Ew);
  V:= Verdict('uEffects.TThing.UnboundMember');
  C((V.Ef = 0) and Eq(V.Es, '?') and Eq(V.Ew, 'calls Free (unbound; receiver AList)'), V.Es + ' | ' + V.Ew);
  V:= Verdict('uEffects.TThing.UseWith');
  C((V.Ef = 0) and Eq(V.Es, '?') and Eq(V.Ew, 'with statement'), V.Es + ' | ' + V.Ew);
  V:= Verdict('uInherited.TChildOutside.AfterConstruction');
  C((V.Ef = 0) and Eq(V.Es, '?') and Eq(V.Ew, 'inherited (ancestor method outside this DB)'), V.Es + ' | ' + V.Ew);
  V:= Verdict('uInherited.TChildInDb.Run');
  C((V.Ef = 0) and Eq(V.Es, 'g') and Eq(V.Ew, 'calls inherited Run (writes global state)'), V.Es + ' | ' + V.Ew);
  V:= Verdict('uInherited.TChildInDb.Quiet');
  C((V.Ef = 1) and Eq(V.Es, ''), V.Es + ' | ' + V.Ew);
  V:= Verdict('uEffects.AddrEscape');
  C((V.Ef = 0) and Eq(V.Es, '?') and Eq(V.Ew, 'writes through FillOut(#0 = L, not classified)'), V.Es + ' | ' + V.Ew);

  // THE LOCAL-TABLE GATE (spec 7.3)
  V:= Verdict('uEffects.TThing.WriteAncestor');
  C((V.Ef = 0) and Eq(V.Es, 's') and Eq(V.Ew, 'writes field FInherited (declared on TBase)'), V.Es + ' | ' + V.Ew);
  V:= Verdict(NestedInner);
  C((V.Ef = 0) and Eq(V.Es, 'g') and Eq(V.Ew, 'writes GCounter (non-local)'), V.Es + ' | ' + V.Ew);
  V:= Verdict('uEffects.TThing.Nested');
  C((V.Ef = 0) and Eq(V.Es, 'g') and Eq(V.Ew, 'calls Inner (writes global state)'), V.Es + ' | ' + V.Ew);
  // POSITIVE CONTROL for the gate: drop the nested routine's local_var rows behind the engine's back.
  const CountSql = 'SELECT COUNT(*) FROM symbols WHERE kind=''local_var'' AND parent_id=(SELECT id FROM symbols WHERE qualified_name=''' + NestedInner + ''')';  // dl:ok sql-injection-concat@2f2f -- REVIEWED 2026-12-09 DTEST4F: concatenates only the literal NestedInner qualified name of this unit's own fixture, never input
  var Before: Integer:= StrToIntDef(TT4.One(FFx, FDb, CountSql), -1);
  var Rc: Integer:= TT4.Exec(FDb, 'DELETE FROM symbols WHERE kind=''local_var'' AND parent_id=(SELECT id FROM symbols WHERE qualified_name=''' + NestedInner + ''')');  // dl:ok sql-injection-concat@0cc5 -- REVIEWED 2026-12-09 DTEST4F: concatenates only the literal NestedInner qualified name of this unit's own fixture, never input
  var After: Integer:= StrToIntDef(TT4.One(FFx, FDb, CountSql), -1);
  var DelN: Integer:= (if Rc = 0 then Before - After else -1);
  C(DelN = 1, 'rc=' + IntToStr(Rc) + ' before=' + IntToStr(Before) + ' after=' + IntToStr(After));
  var Ro: string:= RunIndex(['--resolve-only']);
  C(Rx(Ro, 'stage: purity -- done in'));
  V:= Verdict(NestedInner);
  C((V.Ef = 0) and Eq(V.Es, '?') and Eq(V.Ew, 'local table incomplete (var declarations without local_var rows)'), V.Es + ' | ' + V.Ew);
  Pl:= PurityLine(Ro);
  C(Rx(Pl, '1 gated'), Pl);

  // PER-FILE REINDEX RESTORES THE COLUMNS (acceptance 28)
  var F: string:= TPath.Combine(FSrc, 'uEffects.pas');
  TFile.AppendAllText(F, '// acceptance 28: content changed'#13#10, TEncoding.ASCII);
  TFile.SetLastWriteTimeUtc(F, IncSecond(TTimeZone.Local.ToUniversalTime(Now), BumpSeconds));
  var Out2: string:= RunIndex([]);
  var Nulls: string:= TT4.One(FFx, FDb, 'SELECT count(*) FROM symbol_facts WHERE ifnull(body_loc,0) > 0 AND effect_free IS NULL');
  C(Nulls = '0', Nulls);
  C(Rx(Out2, 'stage: purity -- done in'));
  V:= Verdict(NestedInner);
  C((V.Ef = 0) and Eq(V.Es, 'g'), V.Es + ' | ' + V.Ew);
  var Out3: string:= RunIndex([]);
  C(Rx(Out3, 'stage: purity -- skipped'));
  C(PurityLine(Out3) = '');

  // STALE SOURCE (plan ruling 7)
  var Fc: string:= TPath.Combine(FSrc, 'uCycle.pas');
  TFile.WriteAllText(Fc, TFile.ReadAllText(Fc, TEncoding.ASCII) + '{ edited after indexing }'#13#10, TEncoding.ASCII);
  TFile.SetLastWriteTimeUtc(Fc, IncSecond(TTimeZone.Local.ToUniversalTime(Now), StaleBumpSeconds));
  var Ro2: string:= RunIndex(['--resolve-only']);
  V:= Verdict('uCycle.IsEven');
  C((V.Ef = 0) and Eq(V.Es, '?') and Eq(V.Ew, 'source changed since indexing'), V.Es + ' | ' + V.Ew);
  W:= Verdict('uEffects.AddUp');
  C(W.Ef = 1, W.Es + ' | ' + W.Ew);
  Pl:= PurityLine(Ro2);
  C(Rx(Pl, '1 stale file\(s\)'), Pl);
  var Out4: string:= RunIndex([]);
  V:= Verdict('uCycle.IsEven');
  C(V.Ef = 1, V.Es + ' | ' + V.Ew);
  C(Rx(PurityLine(Out4), '0 stale file\(s\)'), PurityLine(Out4));
end;

procedure TDLT4fs15PurityStageTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs15-purity');
  try
    var S: TScript:= TScript.Create(Fx, FRec);
    try
      S.Run;
    finally
      S.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs15PurityStageTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs15PurityStageTest.T1S15PurityStageCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function AllIds: TArray<string>;
begin
  Result:= nil;
  for var S: string in Ids do
    Result:= Result + [S];
end;

initialization
  TC4Registry.Add('T1S15PurityStageCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4fs15PurityStageTest);

end.
