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
  DLT.T3s5.Common;

const
  Fixtures = 'tests\fixtures\cyclefix\';
  EdgeCut = '- `r1form -> r1title`: recipe: routine-call inversion -- **cut by this plan**';
  NoCycleText = 'No circular unit dependencies found.';

type
  /// <summary>One fixture variant: its scratch copy, index and the `cycles --plan` run of cycle 1.</summary>
  TCase = record
    Root: string;
    Proj: string;
    Db: string;
    Plan: TCfRun;
    Blk: TArray<string>;
    Tx: string;
  end;

/// <summary>Copies a fixture, indexes it and plans it; records the "&lt;letter&gt;0 indexed" and "&lt;letter&gt;1 mechanical (plan dump)" checks.</summary>
/// <param name="pFx">The scratch folder.</param>
/// <param name="pRec">The recorder.</param>
/// <param name="pLetter">The arm letter of the check ids.</param>
/// <param name="pFixture">Fixture folder under tests\fixtures\cyclefix.</param>
/// <param name="pProject">Project file name inside the fixture.</param>
/// <returns>The case.</returns>
function OpenCase(pFx: TC4Fx; pRec: TC4Rec; const pLetter, pFixture, pProject: string): TCase;
begin
  Result.Root:= TT3s5.Tree(pFx, Fixtures + pFixture, pFixture, True);
  Result.Proj:= TPath.Combine(Result.Root, pProject);
  Result.Db:= pFx.P(pFixture + '.sqlite');
  pRec.Add(pLetter + '0 indexed', TT3s5.IndexProject(pFx, Result.Proj, Result.Db) = 0);
  Result.Plan:= TT3s5.RunCycles(pFx, Result.Db, pLetter, ['--plan', '--library-db', 'none']);
  Result.Blk:= TT3s5.Block(Result.Plan.Text, 1);
  Result.Tx:= TT3s5.Join(Result.Blk, #10);
  var D1: TCfCycle:= Result.Plan.Cycle(1);
  pRec.Add(pLetter + '1 mechanical (plan dump)', D1.Verdict = 'mechanical', '[' + D1.Verdict + ' / ' + D1.Refusals + ']');
end;

/// <summary>Follows the plan, re-indexes and asserts no cycle remains; records three checks numbered from pFirst.</summary>
/// <param name="pFx">The scratch folder.</param>
/// <param name="pRec">The recorder.</param>
/// <param name="pCase">The planned case.</param>
/// <param name="pLetter">The arm letter of the check ids.</param>
/// <param name="pFirst">Number of the follower check (the next two follow).</param>
procedure CloseCase(pFx: TC4Fx; pRec: TC4Rec; const pCase: TCase; const pLetter: string; pFirst: Integer);
begin
  var Fo: TCfFollow:= TT3s5.Follow(pFx, pCase.Plan.PlanFile, 1, pCase.Root);
  pRec.Add(pLetter + IntToStr(pFirst) + ' the follower applies it (exit 0)', Fo.ExitCode = 0, 'exit=' + IntToStr(Fo.ExitCode) + ' ' + Fo.Text);
  pRec.Add(pLetter + IntToStr(pFirst + 1) + ' re-indexed', TT3s5.IndexProject(pFx, pCase.Proj, pCase.Db) = 0);
  var After: TCfRun:= TT3s5.RunCycles(pFx, pCase.Db, pLetter + '-after', []);
  pRec.Add(pLetter + IntToStr(pFirst + 2) + ' no cycle remains', TT3s5.Groups(TT3s5.Split(After.Text)) = NoCycleText);
end;

procedure TDLT4bs1CyclefixB3Test.ArmA;
begin
  var C: TCase:= OpenCase(FFx, FRec, 'a', 'r1two', 'R1Extend.dproj');
  FRec.Add('a2 the edge r1form -> r1title is cut by routine-call inversion', C.Tx.Contains(EdgeCut));
  FRec.Add('a3 Step 3 creates R1Title.Untangle with both pointer types and both variables',
    (TT3s5.Join(TT3s5.NewUnits(C.Blk), ',') = 'R1Title.Untangle') and C.Tx.Contains('  TR1TitleOfPtr = function(const pId: Integer): string;') and
    C.Tx.Contains('  TR1TitleLenPtr = function(const pId: Integer): Integer;') and C.Tx.Contains('  R1TitleOfPtr: TR1TitleOfPtr;') and
    C.Tx.Contains('  R1TitleLenPtr: TR1TitleLenPtr;'));
  var Form: string:= TT3s5.Join(TT3s5.FileEdits(C.Blk, 'R1Form.pas'), #10);
  FRec.Add('a4 the line that calls both routines is rewritten once, with both pointers',
    Form.Contains('  Writeln(Format(''[form] %d %s'', [R1TitleLenPtr(pId), R1TitleOfPtr(pId + 1)]));') and
    not Form.Contains('[R1TitleLenPtr(pId), R1TitleOf(pId + 1)]') and not Form.Contains('[R1TitleLen(pId), R1TitleOfPtr(pId + 1)]'), Form);
  var Title: string:= TT3s5.Join(TT3s5.FileEdits(C.Blk, 'R1Title.pas'), #10);
  FRec.Add('a5 R1Title gets ONE initialization section with both assignments',
    Title.Contains('initialization'#10'  R1TitleOfPtr := R1TitleOf;'#10'  R1TitleLenPtr := R1TitleLen;') and
    (TRegEx.Matches(Title, 'initialization').Count = 1), Title);
  CloseCase(FFx, FRec, C, 'a', 6);
end;

procedure TDLT4bs1CyclefixB3Test.ArmB;
begin
  var C: TCase:= OpenCase(FFx, FRec, 'b', 'r1mixed', 'R1Extend.dproj');
  FRec.Add('b2 the edge r1form -> r1title is cut by routine-call inversion', C.Tx.Contains(EdgeCut));
  FRec.Add('b3 the new leaf holds the const AND the pointer',
    (TT3s5.Join(TT3s5.NewUnits(C.Blk), ',') = 'R1Title.Untangle') and C.Tx.Contains('  CR1TitleMax = 9;') and
    C.Tx.Contains('  TR1TitleOfPtr = function(const pId: Integer): string;'));
  var Title: string:= TT3s5.Join(TT3s5.FileEdits(C.Blk, 'R1Title.pas'), #10);
  FRec.Add('b4 R1Title loses the const and assigns the pointer',
    Title.Contains('CR1TitleMax = 9;') and Title.Contains('Delete lines') and Title.Contains('  R1TitleOfPtr := R1TitleOf;'), Title);
  CloseCase(FFx, FRec, C, 'b', 5);
end;

procedure TDLT4bs1CyclefixB3Test.ArmC;
begin
  var C: TCase:= OpenCase(FFx, FRec, 'c', 'sigincycleenum', 'R1Extend.dproj');
  var IEnum: Integer:= C.Tx.IndexOf('  TR1TitleKind = (tkPlain, tkBold);');
  var IPtr: Integer:= C.Tx.IndexOf('  TR1TitleKindPtr = function(const pId: Integer): TR1TitleKind;');
  FRec.Add('c2 the leaf declares the enum, then the pointer type that names it', (IEnum >= 0) and (IPtr > IEnum), 'enum@' + IntToStr(IEnum) + ' ptr@' + IntToStr(IPtr));
  CloseCase(FFx, FRec, C, 'c', 3);
end;
procedure TDLT4bs1CyclefixB3Test.ArmD;
begin
  var Rd: string:= TT3s5.Tree(FFx, Fixtures + 'sigincycle', 'sigincycle', True);
  var Db: string:= FFx.P('sigincycle.sqlite');
  FRec.Add('d0 indexed', (TT3s5.IndexProject(FFx, TPath.Combine(Rd, 'SigInCycle.dproj'), Db) = 0));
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
  FRec.Add('e1 indexed', (TT3s5.IndexProject(FFx, TPath.Combine(Re, 'R1Extend.dproj'), Db) = 0));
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
