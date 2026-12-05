unit DLT.T3s4.RenamePrecise;

/// <summary>Twin of run_rename_precise.ps1 (PARTIAL, 53 of its 76 checks). Lane 144 item 3: rename proves every occurrence. Each sound case is decided by its plan (every occurrence decided) and the written text is proved after the apply; each unsound case must refuse by name, exit 2, sources byte-identical; the gate refusals [no-project] and [no-compile] refuse before any build.</summary>
/// <remarks>NOT twinned (23 checks, they build the fixture with msbuild / dcc, so they stay in the runner): "fixture runs and prints", the 8 "apply: through the gate, exit 0" and 8 "stdout identical to the untouched build" checks of the sound cases c1 c2 c4 c5 c6 c7 r2 r3 (plus "c3 stdout identical"), g4 (the IDE form through the gate), pc3 (build fails after the write), g3 ([dirty-baseline]), pc1 and pc2 (the by-hand capture and shadowing compile and print something else). The sound cases are applied with DRAGLINT_RENAME_TEST_UNGATED=1 for that one spawn (no gate; the written bytes are the same edits the gate would build), so the runner's text checks stay; the refusal and the [no-project] / [no-compile] cases run WITHOUT the seam (they refuse before the gate in the runner too). Spawned hermetic engine; the miniature library is libstub\LibStub.pas indexed into the scratch folder. Category t3s4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_rename_precise.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s4')]
  TDLT3s4RenamePreciseTest = class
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
    procedure T1RenamePreciseCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.T3s4.Common;

const
  FIXTURE = 'tests\fixtures\refactor\rename';
  PROJECT = 'PrecRen.dproj';

function UseOf(const pLab: TRnLab): string;
begin
  Result:= pLab.Root + '\RnUse.pas';
end;

function TypesOf(const pLab: TRnLab): string;
begin
  Result:= pLab.Root + '\RnTypes.pas';
end;
/// <summary>The runner's Local-Rename: `rename --kind param --in Use --line L --col 3` with the given extra arguments.</summary>
function LocalRename(var pRun: TRnRun; const pLab: TRnLab; pLine: Integer; const pTo: string; const pExtra: array of string; pUngated: Boolean): TDLProcResult;
begin
  var A: TArray<string>:= ['rename', '--kind', 'param', '--in', UseOf(pLab), '--line', IntToStr(pLine), '--col', '3', '--to', pTo, '--project', pLab.Dproj,
    '--build-timeout', '600', '--apply', '--no-backup'];
  for var S: string in pExtra do
    A:= A + [S];
  Result:= (if pUngated then TT3s4.EngUngated(pRun.Fx, A) else TT3s4.Eng(pRun.Fx, A));
end;

/// <summary>The sound cases c1 .. c7 and r2, r3.</summary>
procedure SoundCases(var pRun: TRnRun);
begin
  var T: string;
  var L: TRnLab:= TT3s4.Sound(pRun, 'c1', 'RnTypes.TTwoA.Count', 'Tally', 0);
  T:= TT3s4.Txt(UseOf(L));
  pRun.Rec.Add('c1 one line: A and K edited, B and the bare global not', C4Rx(T, 'Writeln\(A\.Tally, '' '', B\.Count, '' '', K\.Tally, '' '', Count\);'), T);
  pRun.Rec.Add('c1 chain: A.Item edited, B.Other not', C4Rx(T, 'A\.Item\.Tally \+ B\.Other\.Count'), T);
  pRun.Rec.Add('c1 library receivers untouched', C4Rx(T, 'Writeln\(L\.Count, '' '', IL\.Count\);'), T);
  pRun.Rec.Add('c1 bare inherited call in TKid edited', C4Rx(TT3s4.Txt(TypesOf(L)), 'Result:= Tally \+ Tally;'), TT3s4.Txt(TypesOf(L)));
  pRun.Rec.Add('c1 local Count untouched', C4Rx(T, 'Count:= 5;'), T);
  var C1: TRnLab:= TT3s4.RunLab(pRun);
  var C1P: TRnPlan:= TT3s4.Plan(pRun.Fx, C1.Db, 'RnTypes.TTwoA.Count', 'Tally', pRun.Lib);
  pRun.Rec.Add('c1 typed: L.Count and IL.Count decided by the receiver''s chain', C1P.Typed >= 2, C1P.Raw);

  L:= TT3s4.Sound(pRun, 'c2', 'RnTypes.TRecX.Count', 'Tally', 0);
  T:= TT3s4.Txt(UseOf(L));
  pRun.Rec.Add('c2 the with on R edited', C4Rx(T, 'with R do Total:= Tally \+ Size;'), T);
  pRun.Rec.Add('c2 the with on N (no such member) is the local: not edited', C4Rx(T, 'with N do Total:= Count \+ Size;'), T);
  pRun.Rec.Add('c2 R.Count edited, local untouched', C4Rx(T, 'R\.Tally:= 7;') and C4Rx(T, 'Count:= 5;'), T);

  L:= TT3s4.Sound(pRun, 'c4', 'RnTypes.TTwoA.Run', 'Exec', 0);
  var X: string:= TT3s4.Txt(TypesOf(L));
  pRun.Rec.Add('c4 override and inherited follow; TTwoB.Run does not', C4Rx(X, 'procedure TKid\.Exec;') and C4Rx(X, 'inherited Exec;') and C4Rx(X, 'procedure TTwoB\.Run;'), X);
  pRun.Rec.Add('c4 call sites', C4Rx(TT3s4.Txt(UseOf(L)), 'A\.Exec; B\.Run; K\.Exec;'), TT3s4.Txt(UseOf(L)));

  L:= TT3s4.Sound(pRun, 'c5', 'RnTypes.IDoer.Act', 'Perform', 0);
  pRun.Rec.Add('c5 the implementer follows', C4Rx(TT3s4.Txt(TypesOf(L)), 'function TDoer\.Perform: Integer;'), TT3s4.Txt(TypesOf(L)));
  L:= TT3s4.Sound(pRun, 'c6', 'RnTypes.TOv.Go', 'Walk', 0);
  pRun.Rec.Add('c6 both overloads', C4Cnt(TT3s4.Txt(TypesOf(L)), 'function TOv\.Walk\(') = 2, TT3s4.Txt(TypesOf(L)));
  L:= TT3s4.Sound(pRun, 'c7', 'RnTypes.TTwoA.FSize', 'FBulk', 0);
  pRun.Rec.Add('c7 property read / write follow', C4Rx(TT3s4.Txt(TypesOf(L)), 'read FBulk write FBulk'), TT3s4.Txt(TypesOf(L)));
  L:= TT3s4.Sound(pRun, 'r2', 'RnTypes.TTwoB.Kind', 'Sort', 0);
  pRun.Rec.Add('r2 the element read is rewritten', TT3s4.Txt(UseOf(L)).Contains('Xs[0].Sort'));
  L:= TT3s4.Sound(pRun, 'r3', 'RnTypes.TTwoB.Capacity', 'Room', 0);
  pRun.Rec.Add('r3 the hard cast to a library type is another symbol: TStringList(P).Capacity untouched', TT3s4.Txt(UseOf(L)).Contains('TStringList(P).Capacity'));
end;

/// <summary>Local rename under a with (c3) and the gate refusals g1, g2.</summary>
procedure LocalAndGateCases(var pRun: TRnRun);
begin
  var P: TRnLab:= TT3s4.RunLab(pRun);
  var A: TDLProcResult:= LocalRename(pRun, P, TT3s4.LineMatching(UseOf(P), '^  Count: Integer;'), 'Tally', ['--db', P.Db], True);
  var T: string:= TT3s4.Txt(UseOf(P));
  pRun.Rec.Add('c3 apply exit 0', A.ExitCode = 0, A.Both);
  pRun.Rec.Add('c3 with R: the member stays; with N: the local follows',
    C4Rx(T, 'with R do Total:= Count \+ Size;') and C4Rx(T, 'with N do Total:= Tally \+ Size;') and C4Rx(T, 'Tally:= 5;'), T);
  P:= TT3s4.RunLab(pRun);
  var H: string:= TT3s4.SrcHash(P.Root);
  A:= LocalRename(pRun, P, TT3s4.LineMatching(UseOf(P), '^  Count: Integer;'), 'Tally', [], False);
  pRun.Rec.Add('c3b no --db: [with-needs-index], exit 2, bytes same', (A.ExitCode = 2) and (A.Both.IndexOf('refused [with-needs-index]') >= 0) and (TT3s4.SrcHash(P.Root) = H), A.Both);
  P:= TT3s4.RunLab(pRun);
  H:= TT3s4.SrcHash(P.Root);
  A:= LocalRename(pRun, P, TT3s4.LineMatching(UseOf(P), '^  Ghost: Integer;'), 'Helper', ['--db', P.Db], False);
  pRun.Rec.Add('c3c new local name already used: [capture-local], exit 2, bytes same', (A.ExitCode = 2) and (A.Both.IndexOf('refused [capture-local]') >= 0) and (TT3s4.SrcHash(P.Root) = H), A.Both);

  P:= TT3s4.RunLab(pRun);
  H:= TT3s4.SrcHash(P.Root);
  A:= TT3s4.Eng(pRun.Fx, ['rename', '--kind', 'symbol', '--name', 'RnTypes.TTwoA.Count', '--to', 'Tally', '--db', P.Db, '--library-db', pRun.Lib, '--apply', '--no-backup']);
  pRun.Rec.Add('g1 no --project: [no-project], exit 2, bytes same', (A.ExitCode = 2) and (A.Both.IndexOf('refused [no-project]') >= 0) and (TT3s4.SrcHash(P.Root) = H), A.Both);
  P:= TT3s4.RunLab(pRun);
  H:= TT3s4.SrcHash(P.Root);
  A:= TT3s4.Apply(pRun.Fx, P.Db, 'RnTypes.TTwoA.Count', 'Tally', pRun.Lib, P.Dproj, ['--build-timeout', '600', '--no-compile']);
  pRun.Rec.Add('g2 --no-compile with --apply: [no-compile], exit 2, bytes same', (A.ExitCode = 2) and (A.Both.IndexOf('refused [no-compile]') >= 0) and (TT3s4.SrcHash(P.Root) = H), A.Both);
end;

procedure TDLT3s4RenamePreciseTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s4precise');
  try
    var Run: TRnRun:= Default(TRnRun);
    Run.Fx:= Fx;
    Run.FixtureRel:= FIXTURE;
    Run.Project:= PROJECT;
    Run.Rec:= FRec;
    Run.Lib:= TT3s4.MakeLib(Fx);
    var Rp: TRnLab:= TT3s4.RunLab(Run);
    var Before: Integer:= StrToIntDef(TT3s4.OneCell(Fx, Rp.Db, 'select count(*) as n from ref_receivers', 'n'), -1);
    FRec.Add('rcv the join writes rows', Before > 0, 'rows=' + IntToStr(Before));
    TFile.AppendAllText(UseOf(Rp), #13#10, TEncoding.ASCII);
    TT3s4.Eng(Fx, ['index', '--project', Rp.Dproj, '--db', Rp.Db, '--library-db', 'none']);
    var After: Integer:= StrToIntDef(TT3s4.OneCell(Fx, Rp.Db, 'select count(*) as n from ref_receivers', 'n'), -2);  // dl:ok magic-literal@ccb3 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('rcv an incremental re-emit of one file keeps the count', After = Before, 'before=' + IntToStr(Before) + ' after=' + IntToStr(After));
    SoundCases(Run);
    LocalAndGateCases(Run);
    TT3s4.Refused(Run, 'r1', 'RnTypes.TKid.AfterConstruction', 'Born', 'override-of-library', Run.Lib, True);
    TT3s4.Refused(Run, 'r4', 'RnTypes.TTwoB.Zeta', 'Theta', 'no-ref-occurrence', Run.Lib, True);
    TT3s4.Refused(Run, 'r5', 'RnTypes.TTwoA.Count', 'Helper', 'capture-bare', Run.Lib, True);
    TT3s4.Refused(Run, 'r6', 'RnTypes.Compute', 'Tally', 'shadowed-at-site', Run.Lib, True);
    TT3s4.Refused(Run, 'r7', 'RnTypes.TKid.Twice', 'Count', 'new-name-collides', Run.Lib, True);
    TT3s4.Refused(Run, 'r8', 'RnTypes.TTwoB.Run', 'Free', 'new-name-in-library', Run.Lib, True);
    TT3s4.Refused(Run, 'r9', 'RnTypes.TTwoA.Count', 'Tally', 'no-library', 'none', True);
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s4RenamePreciseTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s4RenamePreciseTest.T1RenamePreciseCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RenamePreciseCheck', ['rcv the join writes rows', 'rcv an incremental re-emit of one file keeps the count',
    'c1 plan: every occurrence decided', 'c1 one line: A and K edited, B and the bare global not', 'c1 chain: A.Item edited, B.Other not', 'c1 library receivers untouched',
    'c1 bare inherited call in TKid edited', 'c1 local Count untouched', 'c1 typed: L.Count and IL.Count decided by the receiver''s chain',
    'c2 plan: every occurrence decided', 'c2 the with on R edited', 'c2 the with on N (no such member) is the local: not edited', 'c2 R.Count edited, local untouched',
    'c3 apply exit 0', 'c3 with R: the member stays; with N: the local follows', 'c3b no --db: [with-needs-index], exit 2, bytes same',
    'c3c new local name already used: [capture-local], exit 2, bytes same',
    'c4 plan: every occurrence decided', 'c4 override and inherited follow; TTwoB.Run does not', 'c4 call sites',
    'c5 plan: every occurrence decided', 'c5 the implementer follows', 'c6 plan: every occurrence decided', 'c6 both overloads',
    'c7 plan: every occurrence decided', 'c7 property read / write follow',
    'r1 plan names [override-of-library]', 'r1 apply exit 2 naming [override-of-library]', 'r1 sources byte-identical',
    'r2 plan: every occurrence decided', 'r2 the element read is rewritten', 'r3 plan: every occurrence decided',
    'r3 the hard cast to a library type is another symbol: TStringList(P).Capacity untouched',
    'r4 plan names [no-ref-occurrence]', 'r4 apply exit 2 naming [no-ref-occurrence]', 'r4 sources byte-identical',
    'r5 plan names [capture-bare]', 'r5 apply exit 2 naming [capture-bare]', 'r5 sources byte-identical',
    'r6 plan names [shadowed-at-site]', 'r6 apply exit 2 naming [shadowed-at-site]', 'r6 sources byte-identical',
    'r7 plan names [new-name-collides]', 'r7 apply exit 2 naming [new-name-collides]', 'r7 sources byte-identical',
    'r8 plan names [new-name-in-library]', 'r8 apply exit 2 naming [new-name-in-library]', 'r8 sources byte-identical',
    'r9 plan names [no-library]', 'r9 apply exit 2 naming [no-library]', 'r9 sources byte-identical',
    'g1 no --project: [no-project], exit 2, bytes same', 'g2 --no-compile with --apply: [no-compile], exit 2, bytes same']);
  TDUnitX.RegisterTestFixture(TDLT3s4RenamePreciseTest);

end.
