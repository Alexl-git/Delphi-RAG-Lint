unit DLT.T5bs1.CycleEdgeInInclude;
// positive-control: cycle-edge-in-include

/// <summary>Twin of tests\lint-project\cycle-edge-in-include\run_cycle_edge_in_include.ps1: cycle-edge-in-include (hint) reports the {$I} line of a host whose include carries a uses-cycle edge (U) or a symbol the other unit uses (D), one finding per host of a shared include, ships ON, honours --disable and a dl:ok on the {$I} line, and stays silent for inline and outside cycles.</summary>
/// <remarks>28 Checks -> 28 tests (the runner's conditional U / D checks fail when their finding is missing). Scenario folders are copied to scratch; the runner's HermeticEngine is TT3's hermetic copy (no drag-lint.json); every lint-all passes --library-db none as the runner does. Spawned engine. Category t5bs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cycle_edge_in_include.ps1 twin.</summary>
  [TestFixture]
  [Category('t5bs1')]
  TDLT5bs1CycleEdgeInIncludeTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1CycleEdgeInIncludeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T5bs1.Common;

const
  RULE = 'cycle-edge-in-include';
  FIRE = 'tests\lint-project\cycle-edge-in-include\fire';
  IDS: array[0..27] of string = ('index fire exits 0', 'CONTROL fire: circular-uses sees the 3 groups', 'fire: exactly 4 findings (U + D + 2 for the shared include)',
    'fire: all hints', 'U: exactly 1 finding on IncUA.pas', 'U: anchored at the {$I} line of the host', 'U: names host, target, include and the group',
    'U: says drag-lint never edits an include and points at cycles --plan', 'D: exactly 1 finding on IncDA.pas', 'D: anchored at the {$I} line of the host',
    'D: names the symbol, its kind, the include line and the user', 'D: members and fields are not listed', 'S: shared include = 1 finding per host',
    'S: the message adds "also included by" the other host', 'plain lint-all: the rule ships ON', 'control d: --disable = 0', 'lint <file> --rule: the same U finding',
    'index inline exits 0', 'CONTROL inline: a uses cycle exists (circular-uses fires)', 'control (inline): 0 findings',
    'index outside exits 0', 'CONTROL outside: a uses cycle exists (circular-uses fires)', 'control (outside): 0 findings',
    'index marked exits 0', 'control e: the dl:ok on the {$I} line suppresses the finding', 'control e: the marker is neither unused nor stale',
    'control e: the same pair WITHOUT the marker fires (the marker is what silenced it)', 'index unmarked exits 0');

/// <summary>lint-all on a DB with the hermetic engine, library slot empty, plus extra arguments.</summary>
function LintAll(pFx: TC4Fx; const pDb: string; const pExtra: array of string): TArray<TTwinFind>;
begin
  var A: TArray<string>:= ['lint-all', '--db', pDb, '--library-db', 'none'];
  for var S: string in pExtra do
    A:= A + [S];
  Result:= TT3.Finds(pFx, A, True);
end;

/// <summary>Copies a scenario folder and indexes it into its own DB; returns the index exit code.</summary>
function Scenario(pFx: TC4Fx; const pName: string): Integer;
begin
  pFx.CopyFixture('tests\lint-project\cycle-edge-in-include\' + pName, pName);
  Result:= TT3.Go(pFx, ['index', pFx.P(pName), '--db', pFx.P(pName + '.sqlite')], True).ExitCode;
end;

/// <summary>1-based line of the first line of a file text holding a needle, -1 when absent.</summary>
function LineOf(const pText, pNeedle: string): Integer;
begin
  Result:= -1;
  var L: TArray<Integer>:= TT5.Marks(pText, TRegEx.Escape(pNeedle));
  if Length(L) > 0 then
    Result:= L[0];
end;

procedure TDLT5bs1CycleEdgeInIncludeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5bs1cycinc');
  try
    FRec.Add(IDS[0], Scenario(Fx, 'fire') = 0);
    var Db: string:= Fx.P('fire.sqlite');
    var Circ: TArray<TTwinFind>:= LintAll(Fx, Db, ['--rule', 'circular-uses']);
    FRec.Add(IDS[1], Length(Circ) = 3, IntToStr(Length(Circ)));  // dl:ok magic-literal@15f1 -- REVIEWED 2026-12-07 DTEST5B: expectation literal copied from the old runner check
    var Hits: TArray<TTwinFind>:= TT5.OfRule(LintAll(Fx, Db, ['--rule', RULE]), RULE);
    FRec.Add(IDS[2], Length(Hits) = 4, IntToStr(Length(Hits)));  // dl:ok magic-literal@28af -- REVIEWED 2026-12-07 DTEST5B: expectation literal copied from the old runner check
    var NotHint: Integer:= 0;
    for var H: TTwinFind in Hits do
      if H.Severity <> 'hint' then
        Inc(NotHint);
    FRec.Add(IDS[3], NotHint = 0);
    var U: TArray<TTwinFind>:= nil;
    var D: TArray<TTwinFind>:= nil;
    var S: TArray<TTwinFind>:= nil;
    var Fields: Integer:= 0;
    for var H: TTwinFind in Hits do
    begin
      if H.FileName = 'IncUA.pas' then
        U:= U + [H];
      if H.FileName = 'IncDA.pas' then
        D:= D + [H];
      if (H.FileName = 'IncSA.pas') or (H.FileName = 'IncSB.pas') then
        S:= S + [H];
      if H.Msg.Contains('`X` (field)') then
        Inc(Fields);
    end;
    FRec.Add(IDS[4], Length(U) = 1, IntToStr(Length(U)));
    var UOk: Boolean:= Length(U) = 1;
    FRec.Add(IDS[5], UOk and (U[0].Line = LineOf(Fx.Text('fire\IncUA.pas'), '{$I IncUUses.inc}')), (if UOk then IntToStr(U[0].Line) else 'no finding'));
    FRec.Add(IDS[6], UOk and U[0].Msg.Contains('`IncUA`') and U[0].Msg.Contains('`IncUB`') and U[0].Msg.Contains('IncUUses.inc') and U[0].Msg.Contains('(IncUA -> IncUB)'));
    FRec.Add(IDS[7], UOk and U[0].Msg.Contains('never edits an include') and U[0].Msg.Contains('cycles --plan'));
    FRec.Add(IDS[8], Length(D) = 1, IntToStr(Length(D)));  // dl:ok duplicate-code@aff5 -- REVIEWED 2026-12-07 DTEST5B: parallel check blocks mirror the runner step for step
    var DOk: Boolean:= Length(D) = 1;
    FRec.Add(IDS[9], DOk and (D[0].Line = LineOf(Fx.Text('fire\IncDA.pas'), '{$I IncDTypes.inc}')), (if DOk then IntToStr(D[0].Line) else 'no finding'));
    FRec.Add(IDS[10], DOk and D[0].Msg.Contains('`TIncDARec` (record)') and D[0].Msg.Contains('IncDTypes.inc` (line 2)') and D[0].Msg.Contains('`IncDB`'));
    FRec.Add(IDS[11], Fields = 0);
    var Also: Integer:= 0;
    for var H: TTwinFind in S do
      if H.Msg.Contains('also included by') then
        Inc(Also);
    FRec.Add(IDS[12], (Length(S) = 2) and (S[0].FileName <> S[1].FileName), IntToStr(Length(S)));
    FRec.Add(IDS[13], Also = 2);
    FRec.Add(IDS[14], Length(TT5.OfRule(LintAll(Fx, Db, []), RULE)) = 4);  // dl:ok magic-literal@275e -- REVIEWED 2026-12-07 DTEST5B: expectation literal copied from the old runner check
    FRec.Add(IDS[15], Length(TT5.OfRule(LintAll(Fx, Db, ['--disable', RULE]), RULE)) = 0);
    var One: TArray<TTwinFind>:= TT5.OfRule(TT3.Finds(Fx, ['lint', Fx.P('fire\IncUA.pas'), '--db', Db, '--library-db', 'none', '--rule', RULE], True), RULE);
    FRec.Add(IDS[16], Length(One) = 1, IntToStr(Length(One)));
    var Base: Integer:= 17;  // dl:ok large-magic-number@8870, magic-literal@8870, index-possibly-out-of-range@8870 -- REVIEWED 2026-12-07 DTEST5B: expectation literal copied from the old runner check; REVIEWED 2026-12-07 DTEST5B: index is a runner scenario base, bounded by the fixed scenario table
    for var Sc: string in ['inline', 'outside'] do
    begin
      FRec.Add(IDS[Base], Scenario(Fx, Sc) = 0);
      var Dbs: string:= Fx.P(Sc + '.sqlite');
      FRec.Add(IDS[Base + 1], Length(LintAll(Fx, Dbs, ['--rule', 'circular-uses'])) >= 1);
      FRec.Add(IDS[Base + 2], Length(TT5.OfRule(LintAll(Fx, Dbs, ['--rule', RULE]), RULE)) = 0);
      Inc(Base, 3);  // dl:ok magic-literal@9b69 -- REVIEWED 2026-12-07 DTEST5B: expectation literal copied from the old runner check
    end;
    FRec.Add(IDS[23], Scenario(Fx, 'marked') = 0);
    var Mk: string:= Fx.P('marked.sqlite');
    FRec.Add(IDS[24], Length(TT5.OfRule(LintAll(Fx, Mk, ['--rule', RULE]), RULE)) = 0);
    FRec.Add(IDS[25], Length(LintAll(Fx, Mk, ['--rule', 'review-marker-unused'])) + Length(LintAll(Fx, Mk, ['--rule', 'review-marker-stale'])) = 0);
    TT5.Stage(Fx, FIRE, 'unmarked', 'IncUA.pas');
    TT5.Stage(Fx, FIRE, 'unmarked', 'IncUB.pas');
    TT5.Stage(Fx, FIRE, 'unmarked', 'IncUUses.inc');
    var Ix0: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('unmarked'), '--db', Fx.P('unmarked.sqlite')], True);
    var M0: TArray<TTwinFind>:= TT5.OfRule(LintAll(Fx, Fx.P('unmarked.sqlite'), ['--rule', RULE]), RULE);
    FRec.Add(IDS[26], Length(M0) = 1, IntToStr(Length(M0)));
    FRec.Add(IDS[27], Ix0.ExitCode = 0);
  finally
    Fx.Free;
  end;
end;

procedure TDLT5bs1CycleEdgeInIncludeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5bs1CycleEdgeInIncludeTest.T1CycleEdgeInIncludeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CycleEdgeInIncludeCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT5bs1CycleEdgeInIncludeTest);

end.
