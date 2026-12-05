unit DLT.T3s5.CyclefixR1;

/// <summary>Twin of run_cyclefix_r1.ps1 (E18 Task 5): recipe R1, routine-call inversion, in `cycles --plan`: the circular-demo cycle 3 against its oracle and followed end to end, the refusals init-order / signature-in-cycle / unsupported-directive / overloaded-routine / qualified-ref and their positive controls, the extended and the created Untangle leaf, the .dpr / .dproj program registration (q1-q4).</summary>
/// <remarks>Same 54 checks as the runner (one test per Check line: a0-a9 + a2c, b0-b4, c0-c2, d0-d7, e0-e1, f0-f5, g0 g1 h1 i1 j1 k1, l0 l1, n1 n2 n3 x3, o1, p1, q1-q4). Every engine call is a SPAWNED hermetic engine (DLT.T3s5.Common), `cycles --plan` runs with --library-db none and DRAGLINT_TEST_DUMP_PLAN set for that one spawn; tools\follow-cycle-plan.ps1 runs in a pwsh child. Every write lands in a scratch copy (TC4Fx); the fixtures of tests\fixtures\cyclefix and circular-demo are only read. The compile of every applied tree is run_cyclefix_r1_dcc.ps1 and has no twin. Category t3s5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_r1.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s5')]
  TDLT3s5CyclefixR1Test = class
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
    procedure T1CyclefixR1Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.T3s5.Common;

const
  CR = #13#10;
  /// <summary>The circular-demo cycle R1 cuts (cycle 3, DemoBlueprint).</summary>
  DemoCycle = 3;

type
  /// <summary>One variant of r1extend: the plan text of cycle 1 and its dump row.</summary>
  TVar = record
    Ok: Boolean;
    Text: string;
    Dump: TCfCycle;
  end;

  /// <summary>The run state of one script run.</summary>
  TR1 = class
  strict private
    FFx: TC4Fx;
    FRec: TC4Rec;
  public
    constructor Create(pFx: TC4Fx; pRec: TC4Rec);
    function Idx(const pProject, pDb: string): Boolean;
    function Plan(const pDb, pTag: string): TCfRun;
    function Variant(const pTag, pFile, pOld, pNew: string; const pFile2: string = ''; const pOld2: string = ''; const pNew2: string = ''): TVar;
    procedure Run;
  end;

constructor TR1.Create(pFx: TC4Fx; pRec: TC4Rec);
begin
  inherited Create;
  FFx:= pFx;
  FRec:= pRec;
end;

function TR1.Idx(const pProject, pDb: string): Boolean;
begin
  Result:= TT3s5.IndexProject(FFx, pProject, pDb) = 0;
end;

function TR1.Plan(const pDb, pTag: string): TCfRun;
begin
  Result:= TT3s5.RunCycles(FFx, pDb, pTag, ['--plan', '--library-db', 'none']);
end;

function TR1.Variant(const pTag, pFile, pOld, pNew, pFile2, pOld2, pNew2: string): TVar;
begin
  var Dir: string:= TT3s5.Tree(FFx, 'tests\fixtures\cyclefix\r1extend', pTag, True);
  var P: string:= TPath.Combine(Dir, pFile);
  var Changed: Boolean:= TT3s5.Edit(P, pOld, pNew);
  var Ok2: Boolean:= True;
  if pFile2 <> '' then
    Ok2:= TT3s5.Edit(TPath.Combine(Dir, pFile2), pOld2, pNew2);
  var Db: string:= FFx.P(pTag + '.sqlite');
  Result.Ok:= Ok2 and Changed and Idx(TPath.Combine(Dir, 'R1Extend.dproj'), Db);
  var Pl: TCfRun:= Plan(Db, pTag);
  Result.Text:= TT3s5.Join(TT3s5.Block(Pl.Text, 1), #10);
  Result.Dump:= Pl.Cycle(1);
end;

procedure TR1.Run;  // dl:ok cyclomatic-complexity@f508, cognitive-complexity@9f18 -- REVIEWED 2026-12-05 DTEST3: one script transcribed check for check from the runner; each check id maps to one FRec.Add in run order and shares the scratch state
begin
  // --- (a) the demo, cycle 3 ----
  var Demo: string:= TT3s5.Tree(FFx, 'circular-demo', 'circular-demo', True);
  var DbA: string:= FFx.P('demo.sqlite');
  FRec.Add('a0 demo indexed', Idx(TPath.Combine(Demo, 'CircularDemo.dproj'), DbA));
  var Pa: TCfRun:= Plan(DbA, 'a');
  FRec.Add('a1 cycles --plan exit 0', Pa.ExitCode = 0, 'exit=' + IntToStr(Pa.ExitCode));
  var BlkA: TArray<string>:= TT3s5.Block(Pa.Text, DemoCycle);
  var Oracle: string:= TFile.ReadAllText(TDLPaths.Repo('tests\fixtures\cyclefix\oracle\demo-plan-r1.txt'), TEncoding.UTF8).Replace('@@ROOT@@', Demo);
  var Want: TArray<string>:= TT3s5.Step4(TT3s5.Split(Oracle));
  var Got: TArray<string>:= TT3s5.Step4(BlkA);
  var Same: Boolean:= (Length(Want) > 0) and (TT3s5.Join(Got, #10) = TT3s5.Join(Want, #10));
  var Diff: string:= '';
  if not Same then
    for var K: Integer:= 0 to High(Got) + High(Want) + 1 do
    begin
      var G: string:= (if K <= High(Got) then Got[K] else '');
      var W: string:= (if K <= High(Want) then Want[K] else '');
      if G <> W then
      begin
        Diff:= 'line ' + IntToStr(K + 1) + ': got [' + G + '] want [' + W + ']';
        Break;
      end;
    end;
  FRec.Add('a2 Step 4 of cycle 3 equals the oracle (blank / comment lines ignored)', Same, Diff);
  var Broken: TArray<string>:= Copy(Want);
  if Length(Broken) > 2 then
    Broken[2]:= Broken[2] + ' ';
  FRec.Add('a2c positive control: a one-line oracle change is detected', TT3s5.Join(Got, #10) <> TT3s5.Join(Broken, #10));
  var D3: TCfCycle:= Pa.Cycle(DemoCycle);
  FRec.Add('a3 the plan of cycle 3 is mechanical, no refusal (plan dump)', D3.Found and (D3.Verdict = 'mechanical') and (D3.Refusals = ''), D3.Detail);
  var Fo: TCfFollow:= TT3s5.Follow(FFx, Pa.PlanFile, DemoCycle, Demo);
  FRec.Add('a4 the follower applies cycle 3 (exit 0)', Fo.ExitCode = 0, 'exit=' + IntToStr(Fo.ExitCode) + ' ' + Fo.Text);
  var Intf: string:= TT3s5.ReadText(TPath.Combine(Demo, 'DemoBlueprint.Interfaces.pas'));
  FRec.Add('a5 the pointer type mirrors the signature verbatim (J3)',
    Intf.Contains('  TDemoBlueprintViewModelCreatePtr = function(const pFolderId: Integer): IDemoBlueprintViewModel;'));
  var Vm: string:= TT3s5.ReadText(TPath.Combine(Demo, 'DemoBlueprint.ViewModel.pas'));
  FRec.Add('a6 DemoBlueprint.ViewModel assigns it in a new initialization section',
    C4Rx(Vm, '(?s)initialization\r\n  DemoBlueprintViewModelCreatePtr := DemoBlueprintViewModelCreate;\r\n\r\nend\.\r?\n?$'));
  var Bp: string:= TT3s5.ReadText(TPath.Combine(Demo, 'DemoBlueprint.pas'));
  FRec.Add('a7 DemoBlueprint no longer names DemoBlueprint.ViewModel',
    (not Bp.Contains('DemoBlueprint.ViewModel;')) and Bp.Contains('DemoBlueprintViewModelCreatePtr(FFolderId)'));
  FRec.Add('a8 re-indexed', Idx(TPath.Combine(Demo, 'CircularDemo.dproj'), DbA));
  var After: string:= TT3s5.CyclesText(FFx, DbA);
  var GA: string:= TT3s5.Groups(TT3s5.Split(After));
  var GP: string:= TT3s5.Groups(TT3s5.Predicted(BlkA));
  FRec.Add('a9 `cycles` prints 2 groups, [4] and [2], as the plan predicts',
    C4Rx(GA, '(^| )2 circular unit group') and C4Rx(GA, '\[4\] ') and C4Rx(GA, '\[2\] ') and (not C4Rx(GA, '\[3\] ')) and (GA = GP),
    'actual [' + GA + '] predicted [' + GP + ']');

  // --- (b) init-order ----
  var Ib: string:= TT3s5.Tree(FFx, 'tests\fixtures\cyclefix\initorder', 'initorder', True);
  var DbB: string:= FFx.P('initorder.sqlite');
  FRec.Add('b0 indexed', Idx(TPath.Combine(Ib, 'InitOrder.dproj'), DbB));
  var Pb: TCfRun:= Plan(DbB, 'b');
  var TxB: string:= TT3s5.Join(TT3s5.Block(Pb.Text, 1), #10);
  FRec.Add('b1 the routine edge is refused: init-order', TxB.Contains('`DemoBlueprintViewModelCreate` (function): refused: init-order -- `Show`'));
  FRec.Add('b2 the plan is refused with init-order (plan dump) and prints no Step 4',
    (Pb.Cycle(1).Verdict = 'refused') and Pb.Cycle(1).HasKind('init-order') and (not TxB.Contains('### Step 4')), Pb.Cycle(1).Detail);
  var Ic: string:= TT3s5.Tree(FFx, 'tests\fixtures\cyclefix\initorder', 'initorder-control', True);
  var BpC: string:= TPath.Combine(Ic, 'DemoBlueprint.pas');
  var DbC: string:= FFx.P('initorder-control.sqlite');
  FRec.Add('b3 control copy indexed', TT3s5.Edit(BpC, '  GStartupDrawing.Show;' + CR, '') and Idx(TPath.Combine(Ic, 'InitOrder.dproj'), DbC));
  var Pc: TCfRun:= Plan(DbC, 'bc');
  var TxC: string:= TT3s5.Join(TT3s5.Block(Pc.Text, 1), #10);
  FRec.Add('b4 positive control: without `Show` in the initialization the same edge IS cut by R1',
    TxC.Contains('by **routine-call inversion**') and (not TxC.Contains('init-order')) and (Pc.Cycle(1).Verdict = 'mechanical'));

  // --- (c) signature-in-cycle ----
  var Sc: string:= TT3s5.Tree(FFx, 'tests\fixtures\cyclefix\sigincycle', 'sigincycle', True);
  var DbS: string:= FFx.P('sigincycle.sqlite');
  FRec.Add('c0 indexed', Idx(TPath.Combine(Sc, 'SigInCycle.dproj'), DbS));
  var Ps: TCfRun:= Plan(DbS, 'c');
  var TxS: string:= TT3s5.Join(TT3s5.Block(Ps.Text, 1), #10);
  FRec.Add('c1 refused: signature-in-cycle, naming TDemoBlueprintViewModel',
    TxS.Contains('refused: signature-in-cycle -- the signature of `DemoBlueprintViewModelCreate` names `TDemoBlueprintViewModel`'));
  FRec.Add('c2 the plan is refused with signature-in-cycle (plan dump)',
    (Ps.Cycle(1).Verdict = 'refused') and Ps.Cycle(1).HasKind('signature-in-cycle'), '[' + Ps.Cycle(1).Refusals + ']');

  // --- (d) an existing Untangle leaf is extended ----
  var Rx: string:= TT3s5.Tree(FFx, 'tests\fixtures\cyclefix\r1extend', 'r1extend', True);
  var DbX: string:= FFx.P('r1extend.sqlite');
  FRec.Add('d0 indexed', Idx(TPath.Combine(Rx, 'R1Extend.dproj'), DbX));
  var Px: TCfRun:= Plan(DbX, 'd');
  var BlkX: TArray<string>:= TT3s5.Block(Px.Text, 1);
  var TxX: string:= TT3s5.Join(BlkX, #10);
  FRec.Add('d1 Step 3: R1Title.Untangle already exists, no new unit',
    TxX.Contains('- `R1Title.Untangle` already exists (') and (Length(TT3s5.NewUnits(BlkX)) = 0));
  var LeafTx: string:= TT3s5.Join(TT3s5.FileEdits(BlkX, 'R1Title.Untangle.pas'), #10);
  FRec.Add('d2 the insert goes after line 10 (its last interface declaration), inside its type block',
    C4Rx(LeafTx, '(?m)^E\d+\. After line 10 \(`TR1TitleStyle = \(tsPlain, tsBold\);`\), insert:') and
    LeafTx.Contains('  TR1TitleOfPtr = function(const pId: Integer): string;') and (not C4Rx(LeafTx, '(?m)^type$')), LeafTx);
  FRec.Add('d3 the leaf gains System.SysUtils in a new interface uses clause',
    C4Rx(LeafTx, '(?s)After line 6 \(`interface`\), insert:\n```pascal\n\nuses\n  System\.SysUtils;\n```'));
  Fo:= TT3s5.Follow(FFx, Px.PlanFile, 1, Rx);
  FRec.Add('d4 the follower applies it (exit 0)', Fo.ExitCode = 0, 'exit=' + IntToStr(Fo.ExitCode) + ' ' + Fo.Text);
  FRec.Add('d5 no R1Title.Untangle2.pas was created', not TFile.Exists(TPath.Combine(Rx, 'R1Title.Untangle2.pas')));
  FRec.Add('d6 re-indexed', Idx(TPath.Combine(Rx, 'R1Extend.dproj'), DbX));
  var Ax: string:= TT3s5.CyclesText(FFx, DbX);
  FRec.Add('d7 no cycle remains, as predicted',
    (TT3s5.Groups(TT3s5.Split(Ax)) = 'No circular unit dependencies found.') and (TT3s5.Groups(TT3s5.Predicted(BlkX)) = 'No circular unit dependencies found.'), Ax.Trim);

  // --- (e) positive control: the leaf already declares the pointer type ----
  var Rd: string:= TT3s5.Tree(FFx, 'tests\fixtures\cyclefix\r1extend', 'r1dup', True);
  TT3s5.Edit(TPath.Combine(Rd, 'R1Title.Untangle.pas'), '  TR1TitleStyle = (tsPlain, tsBold);' + CR, '  TR1TitleStyle = (tsPlain, tsBold);' + CR + '  TR1TitleOfPtr = Integer;' + CR);
  var DbD: string:= FFx.P('r1dup.sqlite');
  FRec.Add('e0 control copy indexed', Idx(TPath.Combine(Rd, 'R1Extend.dproj'), DbD));
  var Pd: TCfRun:= Plan(DbD, 'e');
  var TxD: string:= TT3s5.Join(TT3s5.Block(Pd.Text, 1), #10);
  FRec.Add('e1 W6 C2: a DIFFERENT TR1TitleOfPtr is not refused -- the lowest free suffix names the pointer (TR1TitleOfPtr2); identical text is reused (run_cyclefix_w6_rest.ps1 c2)',
    (not TxD.Contains('refused: duplicate-identifier')) and TxD.Contains('  TR1TitleOfPtr2 = function') and (Pd.Cycle(1).Verdict = 'mechanical'), Pd.Cycle(1).Detail);

  // --- (f) no leaf yet: R1Title.Untangle is created ----
  var Rf: string:= TT3s5.Tree(FFx, 'tests\fixtures\cyclefix\r1extend', 'r1create', True);
  TFile.Delete(TPath.Combine(Rf, 'R1Title.Untangle.pas'));
  TT3s5.Edit(TPath.Combine(Rf, 'R1Extend.dpr'), '  R1Title.Untangle in ''R1Title.Untangle.pas'',' + CR, '');
  TT3s5.Edit(TPath.Combine(Rf, 'R1Extend.dpr'), '    Writeln(''[main] style '', Ord(tsBold));' + CR, '');
  var Dpj: string:= TPath.Combine(Rf, 'R1Extend.dproj');
  TT3s5.Edit(Dpj, '        <DCCReference Include="R1Title.Untangle.pas"/>' + CR, '');
  var DbF: string:= FFx.P('r1create.sqlite');
  FRec.Add('f0 indexed', Idx(Dpj, DbF));
  var Pf: TCfRun:= Plan(DbF, 'f');
  var BlkF: TArray<string>:= TT3s5.Block(Pf.Text, 1);
  var TxF: string:= TT3s5.Join(BlkF, #10);
  FRec.Add('f1 Step 3 creates R1Title.Untangle with the pointer type and System.SysUtils',
    (TT3s5.Join(TT3s5.NewUnits(BlkF), ',') = 'R1Title.Untangle') and
    TxF.Contains('type'#10'  /// <summary>Signature of R1TitleOf (R1Title), copied verbatim.</summary>'#10'  TR1TitleOfPtr = function(const pId: Integer): string;') and
    TxF.Contains('interface'#10#10'uses'#10'  System.SysUtils;'));
  FRec.Add('f2 the .dproj registers it',
    TT3s5.Join(TT3s5.FileEdits(BlkF, 'R1Extend.dproj'), #10).Contains('<DCCReference Include="R1Title.Untangle.pas"/>'));
  Fo:= TT3s5.Follow(FFx, Pf.PlanFile, 1, Rf);
  FRec.Add('f3 the follower applies it (exit 0) and the unit exists', (Fo.ExitCode = 0) and TFile.Exists(TPath.Combine(Rf, 'R1Title.Untangle.pas')), 'exit=' + IntToStr(Fo.ExitCode) + ' ' + Fo.Text);
  FRec.Add('f4 re-indexed', Idx(Dpj, DbF));
  var Af: string:= TT3s5.CyclesText(FFx, DbF);
  FRec.Add('f5 no cycle remains', TT3s5.Groups(TT3s5.Split(Af)) = 'No circular unit dependencies found.', Af.Trim);

  // --- (g)-(k) fix round 1: directives, qualified calls, overloads ----
  var DeclOld: string:= 'function R1TitleOf(const pId: Integer): string;' + CR + CR + 'implementation';
  var Sd: string:= TT3s5.Tree(FFx, 'tests\fixtures\cyclefix\r1stdcall', 'r1stdcall', True);
  var DbSd: string:= FFx.P('r1stdcall.sqlite');
  FRec.Add('g0 indexed', Idx(TPath.Combine(Sd, 'R1Extend.dproj'), DbSd));
  var Pg: TCfRun:= Plan(DbSd, 'g');
  var TxG: string:= TT3s5.Join(TT3s5.Block(Pg.Text, 1), #10);
  FRec.Add('g1 TR1TitleOfPtr carries `stdcall;`',
    TxG.Contains('  TR1TitleOfPtr = function(const pId: Integer): string; stdcall;') and (Pg.Cycle(1).Verdict = 'mechanical'));
  var Vh: TVar:= Variant('r1neutral', 'R1Title.pas', DeclOld, 'function R1TitleOf(const pId: Integer): string; overload;' + CR + CR + 'implementation');
  FRec.Add('h1 a directive that does not change the type (`overload` on a single routine) is skipped, not refused',
    Vh.Ok and (Vh.Dump.Verdict = 'mechanical') and Vh.Text.Contains('  TR1TitleOfPtr = function(const pId: Integer): string;' + #10), Vh.Dump.Detail);
  var Vi: TVar:= Variant('r1varargs', 'R1Title.pas', DeclOld, 'function R1TitleOf(const pId: Integer): string; cdecl; varargs;' + CR + CR + 'implementation');
  FRec.Add('i1 `varargs` on the declaration: refused: unsupported-directive',
    Vi.Ok and Vi.Text.Contains('refused: unsupported-directive -- `R1TitleOf`: the directive `varargs` changes its procedural type') and Vi.Dump.HasKind('unsupported-directive'), Vi.Dump.Detail);
  var Vj: TVar:= Variant('r1qualified', 'R1Form.pas', '  Writeln(Format(''[form] %s'', [R1TitleOf(pId)]));',
    '  Writeln(Format(''[form] %s'', [R1TitleOf(pId)]));' + CR + '  Writeln(R1Title.R1TitleOf(pId + 1));');
  FRec.Add('j1 W6 C7: the unit-qualified call of the inverted routine is redirected to the pointer, not refused (run_cyclefix_w6_rest.ps1 c7a holds the controls)',
    Vj.Ok and (not Vj.Text.Contains('refused: qualified-ref')) and (Vj.Dump.Verdict = 'mechanical') and Vj.Text.Contains('R1TitleOfPtr(pId + 1)'), Vj.Dump.Detail);
  var Vk: TVar:= Variant('r1overload', 'R1Title.pas', '/// <summary>Title of one item.</summary>',
    'function R1TitleOf(const pName: string): string; overload;' + CR + CR + '/// <summary>Title of one item.</summary>');
  FRec.Add('k1 refused: overloaded-routine (the index binds an overload by name)',
    Vk.Ok and Vk.Text.Contains('refused: overloaded-routine -- `R1TitleOf` is overloaded (2 signatures)') and Vk.Dump.HasKind('overloaded-routine'), Vk.Dump.Detail);

  // --- (l)-(p) fix round 2 ----
  var Su: string:= TT3s5.Tree(FFx, 'tests\fixtures\cyclefix\r1stillused', 'r1stillused', True);
  var DbSu: string:= FFx.P('r1stillused.sqlite');
  FRec.Add('l0 indexed', Idx(TPath.Combine(Su, 'R1StillUsed.dproj'), DbSu));
  var Pl: TCfRun:= Plan(DbSu, 'l');
  var TxL: string:= TT3s5.Join(TT3s5.Block(Pl.Text, 1), #10);
  FRec.Add('l1 C3: the inherited R1Note is a class member, not a use of R1Title -- the edge is cut (run_cyclefix_c3_false_positives.ps1 holds the control)',
    (not TxL.Contains('refused: edge-still-used')) and (Pl.Cycle(1).Verdict = 'mechanical'), Pl.Cycle(1).Detail);
  var Vn: TVar:= Variant('r1export', 'R1Title.pas', DeclOld, 'function R1TitleOf(const pId: Integer): string; export; stdcall;' + CR + CR + 'implementation');
  FRec.Add('n1 (C7) `export; stdcall;`: mechanical, export is neutral and stdcall is still carried into the pointer type',
    Vn.Ok and (Vn.Dump.Verdict = 'mechanical') and C4Rx(Vn.Text, '(?m)^\s*TR1TitleOfPtr = function.*stdcall;'), Vn.Dump.Detail);
  var Vn2: TVar:= Variant('r1bogus', 'R1Title.pas', DeclOld, 'function R1TitleOf(const pId: Integer): string; bogusdir; stdcall;' + CR + CR + 'implementation');
  FRec.Add('n2 control: an unknown directive `bogusdir; stdcall;` still refuses unsupported-directive naming it',
    Vn2.Ok and Vn2.Text.Contains('refused: unsupported-directive -- `R1TitleOf`: the directive `bogusdir` is not one the plan can classify') and Vn2.Dump.HasKind('unsupported-directive'), Vn2.Dump.Detail);
  //REG: n3 (C7) local; is neutral: mechanical
  //REG: n3 (C7) near; is neutral: mechanical
  //REG: n3 (C7) far; is neutral: mechanical
  for var Dir: string in ['local', 'near', 'far'] do
  begin
    var Vd: TVar:= Variant('r1' + Dir, 'R1Title.pas', DeclOld, 'function R1TitleOf(const pId: Integer): string; ' + Dir + ';' + CR + CR + 'implementation');
    FRec.Add('n3 (C7) ' + Dir + '; is neutral: mechanical', Vd.Ok and (Vd.Dump.Verdict = 'mechanical'), Vd.Dump.Detail);
  end;
  var Vo: TVar:= Variant('r1qualother', 'R1Form.pas', '  Writeln(Format(''[form] %s'', [R1TitleOf(pId)]));',
    '  Writeln(Format(''[form] %s'', [R1TitleOf(pId)]));' + CR + '  Writeln(R1Title.R1TitleCount);',
    'R1Title.pas', 'function R1TitleOf(const pId: Integer): string;' + CR + CR + 'implementation',
    'function R1TitleOf(const pId: Integer): string;' + CR + CR + '/// <summary>Number of titles.</summary>' + CR + '/// <returns>A count.</returns>' + CR + 'function R1TitleCount: Integer;' + CR + CR + 'implementation');
  FRec.Add('o1 refused: qualified-ref naming R1TitleCount (that use needs the uses entry the cut removes)',
    Vo.Ok and Vo.Text.Contains('refused: qualified-ref -- line 27 names `R1TitleCount` qualified by its unit') and Vo.Dump.HasKind('qualified-ref'), Vo.Dump.Detail);
  var Vp: TVar:= Variant('r1objrcv', 'R1Form.pas', 'class procedure TR1Form.Open(const pId: Integer);' + CR + 'begin' + CR,
    'type' + CR + '  TR1Local = class' + CR + '    class function R1TitleOf: string;' + CR + '  end;' + CR + CR + 'class function TR1Local.R1TitleOf: string;' + CR + 'begin' + CR + '  Result := ''local'';' + CR + 'end;' + CR + CR +
    'class procedure TR1Form.Open(const pId: Integer);' + CR + 'begin' + CR + '  Writeln(TR1Local.R1TitleOf);' + CR);
  FRec.Add('p1 `TR1Local.R1TitleOf` is no unit-qualified call: still cut by R1, no refusal',
    Vp.Ok and (Vp.Dump.Verdict = 'mechanical') and Vp.Text.Contains('by **routine-call inversion**'), Vp.Dump.Detail);

  // --- (q) final review F2: the declaring unit must stay in the program after the cut ----
  var DprLine: string:= '  R1Title in ''R1Title.pas'',' + CR;
  var DprojLine: string:= '        <DCCReference Include="R1Title.pas"/>' + CR;
  var Vq: TVar:= Variant('r1unlisted', 'R1Extend.dpr', DprLine, '', 'R1Extend.dproj', DprojLine, '');
  var Registered: Boolean:= Vq.Text.Contains('R1Title in ''R1Title.pas''') and Vq.Text.Contains('<DCCReference Include="R1Title.pas"/>') and Vq.Text.Contains('joins the program''s uses');
  FRec.Add('q1 A2: mechanical -- R1Title is registered in the .dpr uses and the .dproj (was refused: unit-leaves-program)',
    Vq.Ok and (Vq.Dump.Verdict = 'mechanical') and (not Vq.Text.Contains('unit-leaves-program')) and Registered, Vq.Dump.Detail);
  var Vq2: TVar:= Variant('r1dprlisted', 'R1Extend.dproj', DprojLine, '');
  FRec.Add('q2 positive control: listed in the .dpr (no DCCReference) -- cut by R1 with NO program edit',
    Vq2.Ok and (Vq2.Dump.Verdict = 'mechanical') and Vq2.Text.Contains('by **routine-call inversion**') and (not Vq2.Text.Contains('R1Title in ''R1Title.pas''')) and
    (not Vq2.Text.Contains('joins the program''s uses')), Vq2.Dump.Detail);
  var Vq3: TVar:= Variant('r1dprojonly', 'R1Extend.dpr', DprLine, '');
  FRec.Add('q3 a DCCReference alone does not link it: the .dpr line is added, no second DCCReference',
    Vq3.Ok and (Vq3.Dump.Verdict = 'mechanical') and Vq3.Text.Contains('R1Title in ''R1Title.pas''') and (C4Cnt(Vq3.Text, 'DCCReference Include="R1Title.pas"') = 0), Vq3.Dump.Detail);
  var Dq4: string:= TT3s5.Tree(FFx, 'tests\fixtures\cyclefix\r1extend', 'r1pkg', True);
  TFile.Delete(TPath.Combine(Dq4, 'R1Extend.dpr'));
  TFile.Delete(TPath.Combine(Dq4, 'R1Extend.dproj'));
  FFx.Put('r1pkg\R1Pkg.dpk', 'package R1Pkg;' + CR + CR + 'contains' + CR + '  R1Title in ''R1Title.pas'',' + CR + '  R1Title.Untangle in ''R1Title.Untangle.pas'',' + CR + '  R1Form in ''R1Form.pas'',' + CR + '  R1Nav in ''R1Nav.pas'';' + CR + CR + 'end.' + CR);
  var DbQ4: string:= FFx.P('r1pkg.sqlite');
  var OkQ4: Boolean:= Idx(TPath.Combine(Dq4, 'R1Pkg.dpk'), DbQ4);
  var Pq4: TCfRun:= Plan(DbQ4, 'r1pkg');
  var TxQ4: string:= TT3s5.Join(TT3s5.Block(Pq4.Text, 1), #10);
  FRec.Add('q4 package .dpk copy: neither the unit-leaves-program refusal nor a program edit',
    OkQ4 and (not TxQ4.Contains('unit-leaves-program')) and (not TxQ4.Contains('R1Title in ''R1Title.pas''')) and (not TxQ4.Contains('joins the program''s uses')),
    '[' + BoolToStr(OkQ4, True) + ' / ' + Pq4.Cycle(1).Verdict + ' / ' + Pq4.Cycle(1).Refusals + ']');
end;

procedure TDLT3s5CyclefixR1Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s5cyclefixr1');
  try
    var Run: TR1:= TR1.Create(Fx, FRec);
    try
      Run.Run;
    finally
      Run.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s5CyclefixR1Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s5CyclefixR1Test.T1CyclefixR1Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1CyclefixR1Check', [
    'a0 demo indexed', 'a1 cycles --plan exit 0', 'a2 Step 4 of cycle 3 equals the oracle (blank / comment lines ignored)',
    'a2c positive control: a one-line oracle change is detected', 'a3 the plan of cycle 3 is mechanical, no refusal (plan dump)',
    'a4 the follower applies cycle 3 (exit 0)', 'a5 the pointer type mirrors the signature verbatim (J3)',
    'a6 DemoBlueprint.ViewModel assigns it in a new initialization section', 'a7 DemoBlueprint no longer names DemoBlueprint.ViewModel', 'a8 re-indexed',
    'a9 `cycles` prints 2 groups, [4] and [2], as the plan predicts', 'b0 indexed', 'b1 the routine edge is refused: init-order',
    'b2 the plan is refused with init-order (plan dump) and prints no Step 4', 'b3 control copy indexed',
    'b4 positive control: without `Show` in the initialization the same edge IS cut by R1', 'c0 indexed',
    'c1 refused: signature-in-cycle, naming TDemoBlueprintViewModel', 'c2 the plan is refused with signature-in-cycle (plan dump)', 'd0 indexed',
    'd1 Step 3: R1Title.Untangle already exists, no new unit', 'd2 the insert goes after line 10 (its last interface declaration), inside its type block',
    'd3 the leaf gains System.SysUtils in a new interface uses clause', 'd4 the follower applies it (exit 0)', 'd5 no R1Title.Untangle2.pas was created',
    'd6 re-indexed', 'd7 no cycle remains, as predicted', 'e0 control copy indexed',
    'e1 W6 C2: a DIFFERENT TR1TitleOfPtr is not refused -- the lowest free suffix names the pointer (TR1TitleOfPtr2); identical text is reused (run_cyclefix_w6_rest.ps1 c2)',
    'f0 indexed', 'f1 Step 3 creates R1Title.Untangle with the pointer type and System.SysUtils', 'f2 the .dproj registers it',
    'f3 the follower applies it (exit 0) and the unit exists', 'f4 re-indexed', 'f5 no cycle remains', 'g0 indexed', 'g1 TR1TitleOfPtr carries `stdcall;`',
    'h1 a directive that does not change the type (`overload` on a single routine) is skipped, not refused',
    'i1 `varargs` on the declaration: refused: unsupported-directive',
    'j1 W6 C7: the unit-qualified call of the inverted routine is redirected to the pointer, not refused (run_cyclefix_w6_rest.ps1 c7a holds the controls)',
    'k1 refused: overloaded-routine (the index binds an overload by name)', 'l0 indexed',
    'l1 C3: the inherited R1Note is a class member, not a use of R1Title -- the edge is cut (run_cyclefix_c3_false_positives.ps1 holds the control)',
    'n1 (C7) `export; stdcall;`: mechanical, export is neutral and stdcall is still carried into the pointer type',
    'n2 control: an unknown directive `bogusdir; stdcall;` still refuses unsupported-directive naming it',
    'o1 refused: qualified-ref naming R1TitleCount (that use needs the uses entry the cut removes)',
    'p1 `TR1Local.R1TitleOf` is no unit-qualified call: still cut by R1, no refusal',
    'q1 A2: mechanical -- R1Title is registered in the .dpr uses and the .dproj (was refused: unit-leaves-program)',
    'q2 positive control: listed in the .dpr (no DCCReference) -- cut by R1 with NO program edit',
    'q3 a DCCReference alone does not link it: the .dpr line is added, no second DCCReference',
    'q4 package .dpk copy: neither the unit-leaves-program refusal nor a program edit', 'n3 (C7) local; is neutral: mechanical',
    'n3 (C7) near; is neutral: mechanical', 'n3 (C7) far; is neutral: mechanical']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT3s5CyclefixR1Test);

end.
