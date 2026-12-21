unit DLT.V210f20.Plan;

/// <summary>move-member engine, slice 1 (plan only): golden plans for a routine and a const, one fixture per named
/// refusal (uses cycle, name clash, a symbol the target cannot see) and a positive control beside each.</summary>
/// <remarks>The fixture project is written once per run (SetupFixture) into the scratch folder and indexed with
/// `--library-db none`; every test reads that index through PlanMoveMember in-process and applies the edits in memory
/// with TTextEditApplier.ApplyToText. Nothing is written to the fixture files. Category v210f20.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4e7.Common,
  DRagLint.Core.Interfaces,
  DRagLint.Refactor.MoveMember;

type
  /// <summary>move-member planner: goldens, refusals, controls.</summary>
  [TestFixture]
  [Category('v210f20')]
  TDLV210f20PlanTest = class
  strict private
    FFx: TT4e7Fx;
    FStore: ISymbolStore;
    function Plan(const pSymbol, pTarget: string): TMoveMemberPlan;
    function Applied(const pPlan: TMoveMemberPlan; const pUnit: string): string;
    procedure ExpectRefused(const pSymbol, pTarget: string; pWhy: TMoveMemberRefusal);
    function ExpectPlanned(const pSymbol, pTarget: string): TMoveMemberPlan;
  public
    /// <summary>Writes and indexes the fixture project once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Releases the store and deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Golden: Twice (used by uMvC and uMvD, both in their implementation sections) moves to uMvB; both users
    /// gain uMvB (one appended, one in a new clause), no uses entry is removed, the source loses header and body.</summary>
    [Test] procedure MoveRoutineUsedByTwoUnits;
    /// <summary>Golden: the const CLimit moves; its now-empty const section goes with it, and the source unit, which
    /// still reads it, gains the target in its implementation uses.</summary>
    [Test] procedure MoveConstDropsEmptySection;
    /// <summary>TShade into uMvHub refuses: uMvD needs uMvHub in its interface and uMvHub's interface uses uMvD.</summary>
    [Test] procedure RefuseUsesCycle;
    /// <summary>Positive control: the same type into uMvB (no back-reference) plans; uMvD gains uMvB in its
    /// interface uses, uMvHub (reads an enum value) in its implementation uses.</summary>
    [Test] procedure CycleControlPlansWithoutBackReference;
    /// <summary>Clash into uMvB refuses (uMvB declares Clash); into uMvC it plans.</summary>
    [Test] procedure RefuseNameClash;
    /// <summary>UsesPriv reads CPriv, private to uMvA's implementation: refused. Control: NeedsBase calls a routine of
    /// another unit, and the plan adds that unit to the target's uses.</summary>
    [Test] procedure RefuseNotVisible;
    /// <summary>Empty request, no such symbol, no such unit, target = source, a parameter (not unit-level), a user that
    /// writes the reference unit-qualified (uMvA.Capped).</summary>
    [Test] procedure RefuseBadRequests;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.Storage.SQLite,
  DRagLint.Refactor.TextEdit;

const
  CRLF = #13#10;

{ The lines joined with CRLF, plus a final CRLF. }
function Lines(const pLines: array of string): string;
begin
  Result:= '';
  for var S in pLines do
    Result:= Result + S + CRLF;
end;

procedure TDLV210f20PlanTest.SetupFixture;
begin
  FFx:= TT4e7Fx.Create('v210f20');
  FFx.Put('mv\mv.dpr', Lines(['program mv;', '', 'uses', '  uMvBase in ''uMvBase.pas'',', '  uMvA in ''uMvA.pas'',',
    '  uMvB in ''uMvB.pas'',', '  uMvC in ''uMvC.pas'',', '  uMvD in ''uMvD.pas'',', '  uMvHub in ''uMvHub.pas'',', '  uMvE in ''uMvE.pas'';', '',
    'begin', 'end.']));
  FFx.Put('mv\uMvBase.pas', Lines(['unit uMvBase;', '', 'interface', '', 'function BaseInc(N: Integer): Integer;', '',
    'implementation', '', 'function BaseInc(N: Integer): Integer;', 'begin', '  Result := N + 1;', 'end;', '', 'end.']));
  FFx.Put('mv\uMvA.pas', Lines(['unit uMvA;', '', 'interface', '', 'uses', '  uMvBase;', '', 'type',
    '  TShade = (shLight, shDark);', '', 'const', '  CLimit = 10;', '', '/// <summary>Doubles N.</summary>',
    'function Twice(N: Integer): Integer;', 'function UsesPriv(N: Integer): Integer;',
    'function NeedsBase(N: Integer): Integer;', 'function Clash(N: Integer): Integer;',
    'function Capped(N: Integer): Integer;', '', 'implementation', '', 'const', '  CPriv = 3;', '',
    'function Twice(N: Integer): Integer;', 'begin', '  Result := N * 2;', 'end;', '',
    'function UsesPriv(N: Integer): Integer;', 'begin', '  Result := N + CPriv;', 'end;', '',
    'function NeedsBase(N: Integer): Integer;', 'begin', '  Result := BaseInc(N);', 'end;', '',
    'function Clash(N: Integer): Integer;', 'begin', '  Result := N;', 'end;', '',
    'function Capped(N: Integer): Integer;', 'begin', '  if N > CLimit then', '    Result := CLimit', '  else',
    '    Result := N;', 'end;', '', 'end.']));
  FFx.Put('mv\uMvB.pas', Lines(['unit uMvB;', '', 'interface', '', 'function Clash(N: Integer): Integer;', '',
    'implementation', '', 'function Clash(N: Integer): Integer;', 'begin', '  Result := -N;', 'end;', '', 'end.']));
  FFx.Put('mv\uMvC.pas', Lines(['unit uMvC;', '', 'interface', '', 'function CUse(N: Integer): Integer;', '',
    'implementation', '', 'uses', '  uMvA;', '', 'function CUse(N: Integer): Integer;', 'begin',
    '  Result := Twice(N) + CLimit;', 'end;', '', 'end.']));
  FFx.Put('mv\uMvD.pas', Lines(['unit uMvD;', '', 'interface', '', 'uses', '  uMvA;', '', 'procedure Paint(S: TShade);',
    'function DTwice(N: Integer): Integer;', '', 'implementation', '', 'procedure Paint(S: TShade);', 'begin', 'end;', '',
    'function DTwice(N: Integer): Integer;', 'begin', '  Result := Twice(N);', 'end;', '', 'end.']));
  FFx.Put('mv\uMvHub.pas', Lines(['unit uMvHub;', '', 'interface', '', 'uses', '  uMvD;', '', 'procedure HubGo;', '',
    'implementation', '', 'uses', '  uMvA;', '', 'procedure HubGo;', 'begin', '  Paint(shDark);', 'end;', '', 'end.']));
  FFx.Put('mv\uMvE.pas', Lines(['unit uMvE;', '', 'interface', '', 'implementation', '', 'uses', '  uMvA;', '',
    'procedure ECall;', 'begin', '  uMvA.Capped(1);', 'end;', '', 'end.']));
  var Ix:= FFx.IndexProj(FFx.P('mv\mv.dpr'), FFx.P('mv.sqlite'), ['--library-db', 'none']);
  Assert.AreEqual(0, Ix.Code, 'index of the fixture project: ' + Ix.Out);
  FStore:= TSQLiteSymbolStore.Create(FFx.P('mv.sqlite'), True);
end;

procedure TDLV210f20PlanTest.TearDownFixture;
begin
  FStore:= nil;
  FreeAndNil(FFx);
end;

function TDLV210f20PlanTest.Plan(const pSymbol, pTarget: string): TMoveMemberPlan;
begin
  var R:= Default(TMoveMemberRequest);
  R.Symbol:= pSymbol;
  R.TargetUnit:= pTarget;
  Result:= PlanMoveMember(FStore, R);
end;

{ The text of one fixture unit after the plan's edits, applied in memory. }
function TDLV210f20PlanTest.Applied(const pPlan: TMoveMemberPlan; const pUnit: string): string;
begin
  var Path:= FFx.P('mv\' + pUnit);
  Result:= TTextEditApplier.ApplyToText(Path, TFile.ReadAllText(Path, TEncoding.ASCII), pPlan.Edits);
end;

procedure TDLV210f20PlanTest.ExpectRefused(const pSymbol, pTarget: string; pWhy: TMoveMemberRefusal);
begin
  var P:= Plan(pSymbol, pTarget);
  Assert.AreEqual(MoveMemberRefusalCode(pWhy), MoveMemberRefusalCode(P.Refusal), pSymbol + ': ' + RenderMoveMemberPlan(P));
  Assert.AreEqual<Integer>(0, Length(P.Edits), pSymbol + ': a refused plan carries no edit');
  Assert.IsTrue(P.Reason <> '', pSymbol + ': a refusal names its reason');
end;

function TDLV210f20PlanTest.ExpectPlanned(const pSymbol, pTarget: string): TMoveMemberPlan;
begin
  Result:= Plan(pSymbol, pTarget);
  Assert.AreEqual('none', MoveMemberRefusalCode(Result.Refusal), pSymbol + ': ' + RenderMoveMemberPlan(Result));
  Assert.IsTrue(Length(Result.Edits) > 0, pSymbol + ': a planned move edits at least the source and the target');
end;

procedure TDLV210f20PlanTest.MoveRoutineUsedByTwoUnits;
const
  GOLDEN =
    'move-member uMvA.Twice -> uMvB' + CRLF +
    'kind: function' + CRLF +
    'uses: uMvC.pas implementation +uMvB' + CRLF +
    'uses: uMvD.pas implementation +uMvB' + CRLF +
    'delete uMvA.pas:14-15' + CRLF +
    'delete uMvA.pas:26-30' + CRLF +
    'insert uMvB.pas:after 6 "/// <summary>Doubles N.</summary>\nfunction Twice(N: Integer): Integer;\n"' + CRLF +
    'insert uMvB.pas:after 13 "function Twice(N: Integer): Integer;\nbegin\n  Result := N * 2;\nend;\n"' + CRLF +
    'insert uMvC.pas:10:7 ", uMvB"' + CRLF +
    'insert uMvD.pas:after 11 "\nuses uMvB;"';
begin
  var P:= ExpectPlanned('uMvA.Twice', 'uMvB');
  Assert.AreEqual(GOLDEN, RenderMoveMemberPlan(P));
  Assert.AreEqual(GOLDEN, RenderMoveMemberPlan(Plan('uMvA.Twice', 'uMvB')), 'two plans render byte-equal');
  var B:= Applied(P, 'uMvB.pas');
  Assert.Contains(B, 'function Clash(N: Integer): Integer;' + CRLF + CRLF + '/// <summary>Doubles N.</summary>' + CRLF +
    'function Twice(N: Integer): Integer;' + CRLF + CRLF + 'implementation' + CRLF);
  Assert.Contains(B, 'end;' + CRLF + CRLF + 'function Twice(N: Integer): Integer;' + CRLF + 'begin' + CRLF +
    '  Result := N * 2;' + CRLF + 'end;' + CRLF + CRLF + 'end.' + CRLF);
  var A:= Applied(P, 'uMvA.pas');
  Assert.DoesNotContain(A, 'Twice');
  Assert.Contains(A, '  uMvBase;' + CRLF, 'no uses entry is removed');
  Assert.Contains(A, 'const' + CRLF + '  CPriv = 3;' + CRLF + CRLF + 'function UsesPriv');
  Assert.Contains(Applied(P, 'uMvC.pas'), '  uMvA, uMvB;' + CRLF);
  Assert.Contains(Applied(P, 'uMvD.pas'), 'implementation' + CRLF + CRLF + 'uses uMvB;' + CRLF + CRLF + 'procedure Paint');
  for var E: TTextEdit in P.Edits do
    Assert.AreEqual<string>('move-member:uMvA.Twice', E.AtomGroup, 'one atomic group');
end;

procedure TDLV210f20PlanTest.MoveConstDropsEmptySection;
const
  GOLDEN =
    'move-member uMvA.CLimit -> uMvB' + CRLF +
    'kind: const' + CRLF +
    'uses: uMvA.pas implementation +uMvB' + CRLF +
    'uses: uMvC.pas implementation +uMvB' + CRLF +
    'delete uMvA.pas:11-13' + CRLF +
    'insert uMvA.pas:after 21 "\nuses uMvB;"' + CRLF +
    'insert uMvB.pas:after 6 "const\n  CLimit = 10;\n"' + CRLF +
    'insert uMvC.pas:10:7 ", uMvB"';
begin
  var P:= ExpectPlanned('uMvA.CLimit', 'uMvB');
  Assert.AreEqual(GOLDEN, RenderMoveMemberPlan(P));
  var A:= Applied(P, 'uMvA.pas');
  Assert.Contains(A, '  TShade = (shLight, shDark);' + CRLF + CRLF + '/// <summary>Doubles N.</summary>' + CRLF);
  Assert.Contains(A, 'implementation' + CRLF + CRLF + 'uses uMvB;' + CRLF + CRLF + 'const' + CRLF + '  CPriv = 3;');
  Assert.Contains(Applied(P, 'uMvB.pas'), 'const' + CRLF + '  CLimit = 10;' + CRLF + CRLF + 'implementation');
end;

procedure TDLV210f20PlanTest.RefuseUsesCycle;
begin
  ExpectRefused('uMvA.TShade', 'uMvHub', mmrUsesCycle);
  Assert.Contains(Plan('uMvA.TShade', 'uMvHub').Reason, 'uMvD -> uMvHub -> uMvD');
end;

procedure TDLV210f20PlanTest.CycleControlPlansWithoutBackReference;
begin
  var P:= ExpectPlanned('uMvA.TShade', 'uMvB');
  var R:= RenderMoveMemberPlan(P);
  Assert.Contains(R, 'uses: uMvD.pas interface +uMvB');
  Assert.Contains(R, 'uses: uMvHub.pas implementation +uMvB');
  Assert.Contains(Applied(P, 'uMvD.pas'), 'uses' + CRLF + '  uMvA, uMvB;' + CRLF + CRLF + 'procedure Paint');
  Assert.Contains(Applied(P, 'uMvB.pas'), 'type' + CRLF + '  TShade = (shLight, shDark);' + CRLF + CRLF + 'implementation');
  Assert.DoesNotContain(Applied(P, 'uMvA.pas'), 'TShade');
end;

procedure TDLV210f20PlanTest.RefuseNameClash;
begin
  ExpectRefused('uMvA.Clash', 'uMvB', mmrNameClash);
  Assert.Contains(Plan('uMvA.Clash', 'uMvB').Reason, 'uMvB.pas:5');
  var C:= Applied(ExpectPlanned('uMvA.Clash', 'uMvC'), 'uMvC.pas');
  Assert.Contains(C, 'function Clash(N: Integer): Integer;' + CRLF + CRLF + 'implementation');
end;

procedure TDLV210f20PlanTest.RefuseNotVisible;
begin
  ExpectRefused('uMvA.UsesPriv', 'uMvB', mmrNotVisible);
  Assert.Contains(Plan('uMvA.UsesPriv', 'uMvB').Reason, 'CPriv');
  var P:= ExpectPlanned('uMvA.NeedsBase', 'uMvB');
  Assert.Contains(RenderMoveMemberPlan(P), 'uses: uMvB.pas implementation +uMvBase');
  Assert.Contains(Applied(P, 'uMvB.pas'), 'implementation' + CRLF + CRLF + 'uses uMvBase;' + CRLF);
end;

procedure TDLV210f20PlanTest.RefuseBadRequests;
begin
  ExpectRefused('', 'uMvB', mmrBadRequest);
  ExpectRefused('uMvA.Twice', '', mmrBadRequest);
  ExpectRefused('uMvA.Nope', 'uMvB', mmrNoTarget);
  ExpectRefused('uMvA.Twice', 'uMvZ', mmrNoTargetUnit);
  ExpectRefused('uMvA.Twice', 'uMvA', mmrBadRequest);
  ExpectRefused('uMvA.Twice.N', 'uMvB', mmrNotUnitLevel);
  ExpectRefused('uMvA.Capped', 'uMvB', mmrUnparsedSite);
  Assert.Contains(Plan('uMvA.Capped', 'uMvB').Reason, 'uMvE.pas:12 writes uMvA.Capped');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210f20PlanTest);

end.
