unit DLT.T4bs1.CyclefixB3;

/// <summary>Twin of run_cyclefix_b3.ps1 (plan 2026-10-25 cycles-fix refusal recipes, B3): recipe R1 for N routines on ONE edge, mixed with movable globals -- (a) r1two: two routines (one line calls both) cut by routine-call inversion, one initialization edit with both assignments, followed and re-indexed with no cycle left; (b) r1mixed: a routine and a const (the const moves into R1Title.Untangle); (c) sigincycleenum: an enum of the cycle in the signature moves into the leaf before the pointer type; positive controls (d) sigincycle stays `refused: signature-in-cycle`, (e) r1two with `cdecl; varargs;` refuses `unsupported-directive` naming R1TitleLen.</summary>
/// <remarks>Same 28 checks as the runner (a0-a8, b0-b7, c0-c5, d0-d1, e0-e2). Every engine call is a SPAWNED hermetic engine (DLT.T3s5.Common); `cycles --plan` runs with --library-db none and DRAGLINT_TEST_DUMP_PLAN set for that one spawn; tools\follow-cycle-plan.ps1 runs in a pwsh child. Every write lands in a scratch copy of tests\fixtures\cyclefix\*; the compile of the applied trees is run_cyclefix_r1_dcc.ps1 and has no twin. Category t4bs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_b3.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs1')]
  TDLT4bs1CyclefixB3Test = class
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    function Idx(const pProject, pDb: string): Boolean;
    function NoCycle(const pDb, pTag: string): Boolean;
    procedure ArmA;
    procedure ArmB;
    procedure ArmC;
    procedure ArmD;
    procedure ArmE;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder and the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1CyclefixB3Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T3s5.Common,
  DLT.T4bs1.Common;

const
  Fixtures = 'tests\fixtures\cyclefix\';
  EdgeCut = '- `r1form -> r1title`: recipe: routine-call inversion -- **cut by this plan**';
  NoCycleText = 'No circular unit dependencies found.';

function TDLT4bs1CyclefixB3Test.Idx(const pProject, pDb: string): Boolean;
begin
  Result:= TT3s5.IndexProject(FFx, pProject, pDb) = 0;
end;

/// <summary>`cycles` on a re-indexed db prints the no-cycle line (the runner's Get-Groups comparison).</summary>
function TDLT4bs1CyclefixB3Test.NoCycle(const pDb, pTag: string): Boolean;
begin
  var Run: TCfRun:= TT3s5.RunCycles(FFx, pDb, pTag, []);
  Result:= TT3s5.Groups(TT3s5.Split(Run.Text)) = NoCycleText;
end;

procedure TDLT4bs1CyclefixB3Test.ArmA;
begin
  var Ra: string:= TT3s5.Tree(FFx, Fixtures + 'r1two', 'r1two', True);
  var Dp: string:= TPath.Combine(Ra, 'R1Extend.dproj');
  var Db: string:= FFx.P('r1two.sqlite');
  FRec.Add('a0 indexed', Idx(Dp, Db));
  var Pa: TCfRun:= TT3s5.RunCycles(FFx, Db, 'a', ['--plan', '--library-db', 'none']);
  var Blk: TArray<string>:= TT3s5.Block(Pa.Text, 1);
  var Tx: string:= TT3s5.Join(Blk, #10);
  var D1: TCfCycle:= Pa.Cycle(1);
  FRec.Add('a1 mechanical (plan dump)', D1.Verdict = 'mechanical', '[' + D1.Verdict + ' / ' + D1.Refusals + ']');
  FRec.Add('a2 the edge r1form -> r1title is cut by routine-call inversion', Tx.Contains(EdgeCut));
  FRec.Add('a3 Step 3 creates R1Title.Untangle with both pointer types and both variables',
    (TT3s5.Join(TT3s5.NewUnits(Blk), ',') = 'R1Title.Untangle') and Tx.Contains('  TR1TitleOfPtr = function(const pId: Integer): string;') and
    Tx.Contains('  TR1TitleLenPtr = function(const pId: Integer): Integer;') and Tx.Contains('  R1TitleOfPtr: TR1TitleOfPtr;') and
    Tx.Contains('  R1TitleLenPtr: TR1TitleLenPtr;'));
  var Form: string:= TT3s5.Join(TT3s5.FileEdits(Blk, 'R1Form.pas'), #10);
  FRec.Add('a4 the line that calls both routines is rewritten once, with both pointers',
    Form.Contains('  Writeln(Format(''[form] %d %s'', [R1TitleLenPtr(pId), R1TitleOfPtr(pId + 1)]));') and
    not Form.Contains('[R1TitleLenPtr(pId), R1TitleOf(pId + 1)]') and not Form.Contains('[R1TitleLen(pId), R1TitleOfPtr(pId + 1)]'), Form);
  var Title: string:= TT3s5.Join(TT3s5.FileEdits(Blk, 'R1Title.pas'), #10);
  FRec.Add('a5 R1Title gets ONE initialization section with both assignments',
    Title.Contains('initialization'#10'  R1TitleOfPtr := R1TitleOf;'#10'  R1TitleLenPtr := R1TitleLen;') and
    (TRegEx.Matches(Title, 'initialization').Count = 1), Title);
  var Fo: TCfFollow:= TT3s5.Follow(FFx, Pa.PlanFile, 1, Ra);
  FRec.Add('a6 the follower applies it (exit 0)', Fo.ExitCode = 0, 'exit=' + IntToStr(Fo.ExitCode) + ' ' + Fo.Text);
  FRec.Add('a7 re-indexed', Idx(Dp, Db));
  FRec.Add('a8 no cycle remains', NoCycle(Db, 'a-after'));
end;

procedure TDLT4bs1CyclefixB3Test.ArmB;
begin
  var Rb: string:= TT3s5.Tree(FFx, Fixtures + 'r1mixed', 'r1mixed', True);
  var Dp: string:= TPath.Combine(Rb, 'R1Extend.dproj');
  var Db: string:= FFx.P('r1mixed.sqlite');
  FRec.Add('b0 indexed', Idx(Dp, Db));
  var Pb: TCfRun:= TT3s5.RunCycles(FFx, Db, 'b', ['--plan', '--library-db', 'none']);
  var Blk: TArray<string>:= TT3s5.Block(Pb.Text, 1);
  var Tx: string:= TT3s5.Join(Blk, #10);
  var D1: TCfCycle:= Pb.Cycle(1);
  FRec.Add('b1 mechanical (plan dump)', D1.Verdict = 'mechanical', '[' + D1.Verdict + ' / ' + D1.Refusals + ']');
  FRec.Add('b2 the edge r1form -> r1title is cut by routine-call inversion', Tx.Contains(EdgeCut));
  FRec.Add('b3 the new leaf holds the const AND the pointer',
    (TT3s5.Join(TT3s5.NewUnits(Blk), ',') = 'R1Title.Untangle') and Tx.Contains('  CR1TitleMax = 9;') and
    Tx.Contains('  TR1TitleOfPtr = function(const pId: Integer): string;'));
  var Title: string:= TT3s5.Join(TT3s5.FileEdits(Blk, 'R1Title.pas'), #10);
  FRec.Add('b4 R1Title loses the const and assigns the pointer',
    Title.Contains('CR1TitleMax = 9;') and Title.Contains('Delete lines') and Title.Contains('  R1TitleOfPtr := R1TitleOf;'), Title);
  var Fo: TCfFollow:= TT3s5.Follow(FFx, Pb.PlanFile, 1, Rb);
  FRec.Add('b5 the follower applies it (exit 0)', Fo.ExitCode = 0, 'exit=' + IntToStr(Fo.ExitCode) + ' ' + Fo.Text);
  FRec.Add('b6 re-indexed', Idx(Dp, Db));
  FRec.Add('b7 no cycle remains', NoCycle(Db, 'b-after'));
end;

procedure TDLT4bs1CyclefixB3Test.ArmC;
begin
  var Rc: string:= TT3s5.Tree(FFx, Fixtures + 'sigincycleenum', 'sigincycleenum', True);
  var Dp: string:= TPath.Combine(Rc, 'R1Extend.dproj');
  var Db: string:= FFx.P('sigincycleenum.sqlite');
  FRec.Add('c0 indexed', Idx(Dp, Db));
  var Pc: TCfRun:= TT3s5.RunCycles(FFx, Db, 'c', ['--plan', '--library-db', 'none']);
  var Tx: string:= TT3s5.Join(TT3s5.Block(Pc.Text, 1), #10);
  var D1: TCfCycle:= Pc.Cycle(1);
  FRec.Add('c1 mechanical (plan dump)', D1.Verdict = 'mechanical', '[' + D1.Verdict + ' / ' + D1.Refusals + ']');
  var IEnum: Integer:= Tx.IndexOf('  TR1TitleKind = (tkPlain, tkBold);');
  var IPtr: Integer:= Tx.IndexOf('  TR1TitleKindPtr = function(const pId: Integer): TR1TitleKind;');
  FRec.Add('c2 the leaf declares the enum, then the pointer type that names it', (IEnum >= 0) and (IPtr > IEnum), 'enum@' + IntToStr(IEnum) + ' ptr@' + IntToStr(IPtr));
  var Fo: TCfFollow:= TT3s5.Follow(FFx, Pc.PlanFile, 1, Rc);
  FRec.Add('c3 the follower applies it (exit 0)', Fo.ExitCode = 0, 'exit=' + IntToStr(Fo.ExitCode) + ' ' + Fo.Text);
  FRec.Add('c4 re-indexed', Idx(Dp, Db));
  FRec.Add('c5 no cycle remains', NoCycle(Db, 'c-after'));
end;

procedure TDLT4bs1CyclefixB3Test.ArmD;
begin
  var Rd: string:= TT3s5.Tree(FFx, Fixtures + 'sigincycle', 'sigincycle', True);
  var Db: string:= FFx.P('sigincycle.sqlite');
  FRec.Add('d0 indexed', Idx(TPath.Combine(Rd, 'SigInCycle.dproj'), Db));
  var Pd: TCfRun:= TT3s5.RunCycles(FFx, Db, 'd', ['--plan', '--library-db', 'none']);
  FRec.Add('d1 still refused: signature-in-cycle', Pd.Text.Contains('refused: signature-in-cycle'));
end;

procedure TDLT4bs1CyclefixB3Test.ArmE;
begin
  var Re: string:= TT3s5.Tree(FFx, Fixtures + 'r1two', 'r1twovarargs', True);
  var Tp: string:= TPath.Combine(Re, 'R1Title.pas');
  var Old: string:= 'function R1TitleLen(const pId: Integer): Integer;'#13#10#13#10'implementation';
  FRec.Add('e0 the declaration was found', TT3s5.ReadText(Tp).Contains(Old));
  TT3s5.Edit(Tp, Old, 'function R1TitleLen(const pId: Integer): Integer; cdecl; varargs;'#13#10#13#10'implementation');
  var Db: string:= FFx.P('r1twovarargs.sqlite');
  FRec.Add('e1 indexed', Idx(TPath.Combine(Re, 'R1Extend.dproj'), Db));
  var Pe: TCfRun:= TT3s5.RunCycles(FFx, Db, 'e', ['--plan', '--library-db', 'none']);
  var D1: TCfCycle:= Pe.Cycle(1);
  FRec.Add('e2 refused: unsupported-directive naming R1TitleLen',
    Pe.Text.Contains('refused: unsupported-directive -- `R1TitleLen`: the directive `varargs` changes its procedural type') and D1.HasKind('unsupported-directive'),
    '[' + D1.Verdict + ' / ' + D1.Refusals + ']');
end;

procedure TDLT4bs1CyclefixB3Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FFx:= TC4Fx.Create('t4bs1b3');
  ArmA;
  ArmB;
  ArmC;
  ArmD;
  ArmE;
end;

procedure TDLT4bs1CyclefixB3Test.TearDownFixture;
begin
  FFx.Free;
  FRec.Free;
end;

procedure TDLT4bs1CyclefixB3Test.T1CyclefixB3Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CyclefixB3Check', ['a0 indexed', 'a1 mechanical (plan dump)', 'a2 the edge r1form -> r1title is cut by routine-call inversion',
    'a3 Step 3 creates R1Title.Untangle with both pointer types and both variables',
    'a4 the line that calls both routines is rewritten once, with both pointers', 'a5 R1Title gets ONE initialization section with both assignments',
    'a6 the follower applies it (exit 0)', 'a7 re-indexed', 'a8 no cycle remains', 'b0 indexed', 'b1 mechanical (plan dump)',
    'b2 the edge r1form -> r1title is cut by routine-call inversion', 'b3 the new leaf holds the const AND the pointer',
    'b4 R1Title loses the const and assigns the pointer', 'b5 the follower applies it (exit 0)', 'b6 re-indexed', 'b7 no cycle remains', 'c0 indexed',
    'c1 mechanical (plan dump)', 'c2 the leaf declares the enum, then the pointer type that names it', 'c3 the follower applies it (exit 0)', 'c4 re-indexed',
    'c5 no cycle remains', 'd0 indexed', 'd1 still refused: signature-in-cycle', 'e0 the declaration was found', 'e1 indexed',
    'e2 refused: unsupported-directive naming R1TitleLen']);
  TDUnitX.RegisterTestFixture(TDLT4bs1CyclefixB3Test);

end.
