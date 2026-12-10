unit DLT.T4fs11.CyclefixR2;

/// <summary>Twin of run_cyclefix_r2.ps1 (E18 Task 6; DTEST4F slice 11, 1.68/1.69, under the parity gate): recipe R2, member hand-over through an extracted interface, in `cycles --plan`: the circular-demo cycle 2 against its oracle and followed end to end (a), memberwrite and its control (b), classmethod (c), the extended leaf r2extend (d, e), one mutation per refusal kind with the fix-round controls (f), --library-db none (i), the stub library (g), a missing --library-db (h), and z1 the real library DBs unchanged (size + mtime).</summary>
/// <remarks>Twin of run_cyclefix_r2.ps1, check for check (all 75 labels: the 74 checks of the earlier t3s5b twin plus z1, which here stats the real library DB folder before and after exactly as the runner's Get-LibStamp, reading directory entries only). `cycles --plan` reads class ancestry from the ONE scratch copy of the platform library DB (DLT.T4fs11.Common TS11Lib: one copy per DLTester process, deleted at process end; the real library DB is never given to an engine); the no-library cases get a stub library (an index of one empty unit).
/// Every engine call is a spawned hermetic engine; tools\follow-cycle-plan.ps1 runs in a pwsh child (PWSH-ALLOW: subject tools\follow-cycle-plan.ps1, unit DLT.T4fs11.CyclefixR2, why: the checks assert the follower's exit code on the plan, as the runner does); every write lands in a TC4Fx scratch copy (tests\fixtures\cyclefix and circular-demo are only read).
/// The compile of every applied tree is run_cyclefix_r2_dcc.ps1 and is not part of this runner. Without the platform library DB every test passes as SKIP, as the runner exits SKIP. Category t4fs11.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_r2.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs11')]
  TDLT4fs11CyclefixR2Test = class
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
    procedure T1CyclefixR2FullCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T3s5.Common,
  DLT.T3s5b.Common,
  DLT.T4fs11.Common;

const
  LF = #10;
  CRLF = #13#10;
  /// <summary>The circular-demo cycle R2 cuts (cycle 2, DemoGagePort / DemoUIConnect).</summary>
  DemoCycle = 2;
  /// <summary>The oracle line a2c alters (0-based).</summary>
  BrokenLine = 5;
  G = 'DemoGagePort.pas';
  U = 'DemoUIConnect.pas';
  NoCycle = 'No circular unit dependencies found.';
  LeafHeadRx = '(?s)unit DemoGagePort\.Untangle;.*uses\n  ';
  FieldLine = '    FLastGage: Integer;';
  PropLine = '    property LastGage: Integer read FLastGage write FLastGage;';
  DataLine = '    Log.Add(''data '' + InBuf);';
  AsLine = '  with Owner as TDemoGagePort do';
  ClassUsesType = '  System.Classes;' + LF + LF + 'type';
  LogProp = '    property Log: TStrings read FLog;';
  DprLine = '  DemoGagePort in ''DemoGagePort.pas'',';
  DprojLine = '        <DCCReference Include="DemoGagePort.pas"/>';
  CutBy = 'by **member hand-over through an extracted interface**';
  /// <summary>The runner's $InfoDecl: a class with a nested type.</summary>
  InfoDecl = '  /// <summary>Describes a gage.</summary>' + LF + '  TDemoGageInfo = class' + LF + '  public' + LF + '    type' + LF +
    '      /// <summary>How a reading is scaled.</summary>' + LF + '      TKind = (gkPlain, gkScaled);' + LF + '  end;' + LF;
  /// <summary>The runner's $AttachGuarded: the `is`-guarded `with Owner as` of Attach.</summary>
  Guarded = '  if not (Owner is TDemoGagePort) then' + LF + '    Exit;' + LF + AsLine + LF + '    Log.Add(Format(''ui connected (last gage %d)'', [LastGage]));' + LF;
  /// <summary>The runner's $AttachTryUnguarded: the same cast inside try / except on EInvalidCast.</summary>
  TryUnguarded = '  try' + LF + '    with Owner as TDemoGagePort do' + LF + '      Log.Add(Format(''ui connected (last gage %d)'', [LastGage]));' + LF +
    '  except' + LF + '    on EInvalidCast do' + LF + '      Exit;' + LF + '  end;' + LF;
  /// <summary>The runner's $Clean edit: the write inside the `with` body.</summary>
  WriteLine = '    LastGage := 0; // <-- a WRITE through the with: an interface of reads cannot carry it' + LF;
  NoUsesSystemRx = '(?m)^  System[;,]\r?$';
  RefusedClass = '`TDemoGagePort` (class): refused: ';
  /// <summary>The runners' $GuidRx.</summary>
  GuidRx = '\{[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}\}';

type
  /// <summary>One variant plan (the runners' Get-VariantPlan).</summary>
  TVar = record
    Ok: Boolean;
    Text: string;
    Blk: TArray<string>;
    Dump: TCfCycle;
    PlanFile: string;
    Db: string;
    Dproj: string;
  end;

  /// <summary>One refusal case of (f).</summary>
  TCase = record
    Id, Kind, Needle: string;
    Edits: TArray<TEd>;
    Stub: Boolean;
  end;

  /// <summary>The run state of one script run.</summary>
  TR2 = class  // dl:ok high-response@1ef4 -- REVIEWED 2026-12-06 DTEST3: one runner script transcribed check for check; its run state class calls every fixture helper the runner calls
  strict private
    FFx: TC4Fx;
    FRec: TC4Rec;
    FLib: string;
    FStub: string;
    FCleanDir: string;
    FTxA: string;
    FErrA: string;
    function Idx(const pProject, pDb: string): Boolean;
    function Plan(const pDb, pTag, pLib: string): TCfRun;
    function Variant(const pFrom, pDirTag: string; const pEdits: TArray<TEd>; const pTag, pLib: string): TVar;
    function VarDetail(const pV: TVar): string;
    function NoneLeft(const pDb, pTag: string; out pDetail: string): Boolean;
    function Mech(const pV: TVar): Boolean;
    function ClassesVariant(const pTag, pLogType: string; const pMore: TArray<TEd>): TVar;
    function Cases: TArray<TCase>;
    procedure RunSetup;
    procedure RunA;
    procedure RunBtoE;
    procedure RunF;
    procedure RunFControls;
    procedure RunFQualified;
    procedure RunIGH;
  public
    constructor Create(pFx: TC4Fx; pRec: TC4Rec);
    procedure Run;
  end;

function Ed(const pFile, pOld, pNew: string): TEd;
begin
  Result:= TT3s5bTx.Ed(pFile, pOld, pNew);
end;

function Mk(const pId, pKind, pNeedle: string; const pEdits: TArray<TEd>; pStub: Boolean = False): TCase;
begin
  Result.Id:= pId;
  Result.Kind:= pKind;
  Result.Needle:= pNeedle;
  Result.Edits:= pEdits;
  Result.Stub:= pStub;
end;

/// <summary>The runner's $KindMember: a property Kind of the nested type TDemoGageInfo.TKind, read in the with body.</summary>
function KindMember: TArray<TEd>;
begin
  Result:= [Ed(G, FieldLine, FieldLine + LF + '    FKind: TDemoGageInfo.TKind;'),
    Ed(G, PropLine, PropLine + LF + '    /// <summary>The scaling.</summary>' + LF + '    property Kind: TDemoGageInfo.TKind read FKind;'),
    Ed(U, DataLine, '    Log.Add(''data '' + InBuf + IntToStr(Ord(Kind)));')];
end;

/// <summary>A field and property Gauge of type pType, tested in the with body (f20 / f28 / f30).</summary>
function GaugeOf(const pType: string): TArray<TEd>;
begin
  Result:= [Ed(G, FieldLine, FieldLine + LF + '    FGauge: ' + pType + ';'), Ed(G, PropLine, PropLine + LF + '    property Gauge: ' + pType + ' read FGauge;'),
    Ed(U, DataLine, DataLine + LF + '    if Gauge <> nil then' + LF + '      Exit;')];
end;

/// <summary>Get-Md5Guid: MD5 of the UTF-8 text as {8-4-4-4-12}, upper case.</summary>
function Md5Guid(const pText: string): string;
begin
  var M: TMatch:= TRegEx.Match(UpperCase(THashMD5.GetHashString(pText)), '^(.{8})(.{4})(.{4})(.{4})(.{12})$');
  var Parts: TArray<string>:= nil;
  for var I: Integer:= 1 to M.Groups.Count - 1 do
    Parts:= Parts + [M.Groups[I].Value];
  Result:= '{' + string.Join('-', Parts) + '}';
end;

/// <summary>Get-Code34: the code of Steps 3 and 4 (headings, E-lines, fenced lines), GUIDs as {GUID}.</summary>
function Code34(const pBlk: TArray<string>): TArray<string>;
begin
  Result:= nil;
  var InSteps: Boolean:= False;
  var Fence: Boolean:= False;
  for var L: string in pBlk do
  begin
    if C4Rx(L, '^### Step 3') then
    begin
      InSteps:= True;
      Continue;
    end;
    if InSteps and C4Rx(L, '^### Checklist') then
      Break;
    if (not InSteps) or L.StartsWith('# ') then
      Continue;
    if C4Rx(L, '^```') then
    begin
      Fence:= not Fence;
      Result:= Result + [L.TrimRight];
      Continue;
    end;
    var T: string:= L.Trim;
    if (T = '') or T.StartsWith('//') then
      Continue;
    if Fence or C4Rx(L, '^#### ') or C4Rx(L, '^E\d+\. ') then
      Result:= Result + [TRegEx.Replace(L.TrimRight, GuidRx, '{GUID}', [roIgnoreCase])];
  end;
end;

constructor TR2.Create(pFx: TC4Fx; pRec: TC4Rec);
begin
  inherited Create;
  FFx:= pFx;
  FRec:= pRec;
end;

function TR2.Idx(const pProject, pDb: string): Boolean;
begin
  Result:= TT3s5.IndexProject(FFx, pProject, pDb) = 0;
end;

function TR2.Plan(const pDb, pTag, pLib: string): TCfRun;
begin
  Result:= TT3s5.RunCycles(FFx, pDb, pTag, ['--plan', '--library-db', pLib]);
end;

function TR2.Variant(const pFrom, pDirTag: string; const pEdits: TArray<TEd>; const pTag, pLib: string): TVar;
begin
  var Dir: string;
  var Ok: Boolean:= TT3s5bTx.NewVariant(FFx, pFrom, pDirTag, pEdits, Dir);
  Result.Dproj:= TDirectory.GetFiles(Dir, '*.dproj')[0];
  Result.Db:= FFx.P(pTag + '.sqlite');
  var OkIdx: Boolean:= Idx(Result.Dproj, Result.Db);
  var Pl: TCfRun:= Plan(Result.Db, pTag, pLib);
  Result.Ok:= Ok and OkIdx;
  Result.Blk:= TT3s5.Block(Pl.Text, 1);
  Result.Text:= TT3s5.Join(Result.Blk, LF);
  Result.Dump:= Pl.Cycle(1);
  Result.PlanFile:= Pl.PlanFile;
end;

function TR2.VarDetail(const pV: TVar): string;  // dl:ok method-could-be-static@4401 -- REVIEWED 2026-12-09 DTEST4F: copied unchanged from the t3s5b twin of the same runner; the checks share script state by design
begin
  Result:= '[' + pV.Dump.Verdict + ' / ' + pV.Dump.Refusals + ']';
end;

function TR2.NoneLeft(const pDb, pTag: string; out pDetail: string): Boolean;
begin
  var R: TCfRun:= TT3s5.RunCycles(FFx, pDb, pTag, []);
  pDetail:= R.Text.Trim;
  Result:= TT3s5.Groups(TT3s5.Split(R.Text)) = NoCycle;
end;

function TR2.Mech(const pV: TVar): Boolean;  // dl:ok method-could-be-static@e7ec -- REVIEWED 2026-12-09 DTEST4F: copied unchanged from the t3s5b twin of the same runner; the checks share script state by design
begin
  Result:= pV.Ok and SameText(pV.Dump.Verdict, 'mechanical');
end;

function TR2.ClassesVariant(const pTag, pLogType: string; const pMore: TArray<TEd>): TVar;
begin
  Result:= Variant(FCleanDir, pTag, [Ed(G, ClassUsesType, '  Classes;' + LF + LF + 'type'), Ed(G, LogProp, '    property Log: ' + pLogType + ' read FLog;')] + pMore, pTag, FLib);
end;

procedure TR2.RunSetup;
begin
  FLib:= TS11Lib.Path(True);
  FRec.Add('s0 the platform library was copied into the scratch dir', TS11Lib.SizeOf(FLib) = TS11Lib.SizeOf(TS11Lib.Source(True)), FLib);
  FFx.Put('stublib\R2Stub.pas', 'unit R2Stub;' + LF + LF + 'interface' + LF + LF + 'implementation' + LF + LF + 'end.' + LF);
  FStub:= FFx.P('stub-library.sqlite');
  var R: TDLProcResult:= TT3.Go(FFx, ['index', FFx.P('stublib'), '--db', FStub], True);
  FRec.Add('s1 a stub library (one empty unit) was indexed', (R.ExitCode = 0) and TFile.Exists(FStub), 'exit=' + IntToStr(R.ExitCode));
end;

procedure TR2.RunA;
begin
  var Demo: string:= TT3s5.Tree(FFx, 'circular-demo', 'circular-demo', True);
  var DbA: string:= FFx.P('demo.sqlite');
  FRec.Add('a0 demo indexed', Idx(TPath.Combine(Demo, 'CircularDemo.dproj'), DbA));
  var Pa: TCfRun:= Plan(DbA, 'a', FLib);
  FErrA:= Pa.ErrText;
  FRec.Add('a1 cycles --plan exit 0', Pa.ExitCode = 0, 'exit=' + IntToStr(Pa.ExitCode));
  var BlkA: TArray<string>:= TT3s5.Block(Pa.Text, DemoCycle);
  var Oracle: string:= TFile.ReadAllText(TDLPaths.Repo('tests\fixtures\cyclefix\oracle\demo-plan-r2.txt'), TEncoding.UTF8).Replace('@@ROOT@@', Demo);
  var Want: TArray<string>:= Code34(TT3s5.Split(Oracle));
  var Got: TArray<string>:= Code34(BlkA);
  var Same: Boolean:= (Length(Want) > 0) and (TT3s5.Join(Got, LF) = TT3s5.Join(Want, LF));  // dl:ok duplicate-code@1967 -- REVIEWED 2026-12-06 DTEST3: the oracle line diff of run_cyclefix_r2 mirrors its sibling twin in area t3s5 (run_cyclefix_r1); another area, left as is by the slice rule
  var Diff: string:= '';
  if not Same then
    for var K: Integer:= 0 to High(Got) + High(Want) + 1 do
    begin
      var Gk: string:= (if K <= High(Got) then Got[K] else '');
      var Wk: string:= (if K <= High(Want) then Want[K] else '');
      if Gk <> Wk then
      begin
        Diff:= 'line ' + IntToStr(K + 1) + ': got [' + Gk + '] want [' + Wk + ']';
        Break;
      end;
    end;
  FRec.Add('a2 Steps 3-4 of cycle 2 equal the oracle (code lines; GUID by pattern)', Same, Diff);
  var Broken: TArray<string>:= Copy(Want);
  if Length(Broken) > BrokenLine then
    Broken[BrokenLine]:= Broken[BrokenLine] + ' ';
  FRec.Add('a2c positive control: a one-line oracle change is detected', TT3s5.Join(Got, LF) <> TT3s5.Join(Broken, LF));
  FTxA:= TT3s5.Join(BlkA, LF);
  var Guid: string:= Md5Guid('DemoGagePort.Untangle.IDemoGagePortSurface');
  FRec.Add('a3 the GUID is MD5(`DemoGagePort.Untangle.IDemoGagePortSurface`) as {8-4-4-4-12}', FTxA.Contains('    [''' + Guid + ''']'), Guid);
  var D2: TCfCycle:= Pa.Cycle(DemoCycle);
  FRec.Add('a4 the plan of cycle 2 is mechanical, no refusal (plan dump)', D2.Found and SameText(D2.Verdict, 'mechanical') and (D2.Refusals = ''), D2.Detail);
  var UiTx: string:= TT3s5.Join(TT3s5.FileEdits(BlkA, U), LF);
  FRec.Add('a5 line 57 (Sender: TObject) is cast through TComponent',
    C4Rx(UiTx, '(?s)Replace line 57\. .*?New text:\n```pascal\n  with TComponent\(Sender\) as IDemoGagePortSurface do\n'));
  FRec.Add('a6 line 49 (Owner: TComponent) is cast as is',
    C4Rx(UiTx, '(?s)Replace line 49\. .*?New text:\n```pascal\n  with Owner as IDemoGagePortSurface do\n'));
  var Fo: TCfFollow:= TT3s5.Follow(FFx, Pa.PlanFile, DemoCycle, Demo);
  FRec.Add('a7 the follower applies cycle 2 (exit 0)', Fo.ExitCode = 0, 'exit=' + IntToStr(Fo.ExitCode) + ' ' + Fo.Text);
  var Leaf: string:= TT3s5.ReadText(TPath.Combine(Demo, 'DemoGagePort.Untangle.pas'));
  FRec.Add('a8 DemoGagePort.Untangle carries the interface with read-only properties',
    Leaf.Contains('  IDemoGagePortSurface = interface') and Leaf.Contains('    property Log: TStrings read GetLog;') and
    Leaf.Contains('    property LastGage: Integer read GetLastGage;') and C4Rx(Leaf, 'uses' + CRLF + '  System\.Classes;'));
  var Gp: string:= TT3s5.ReadText(TPath.Combine(Demo, G));
  FRec.Add('a9 TDemoGagePort implements it (heritage + getter bodies)',
    Gp.Contains('TDemoGagePort = class(TComponent, IDemoGagePortSurface)') and Gp.Contains('function TDemoGagePort.GetLog: TStrings;' + CRLF + 'begin' + CRLF + '  Result := FLog;'));
  var Ui: string:= TT3s5.ReadText(TPath.Combine(Demo, U));
  var Code: TArray<string>:= nil;
  for var L: string in Ui.Split([CRLF]) do
    if not L.TrimLeft.StartsWith('//') then
      Code:= Code + [L];
  var UiCode: string:= TT3s5.Join(Code, LF);
  FRec.Add('a10 the code of DemoUIConnect no longer names DemoGagePort or TDemoGagePort',
    (not C4Rx(UiCode, '(?m)^\s*DemoGagePort\s*;')) and (not C4Rx(UiCode, '\bTDemoGagePort\b')) and Ui.Contains('Supports(Sender, IDemoGagePortSurface)'));
  FRec.Add('a11 re-indexed', Idx(TPath.Combine(Demo, 'CircularDemo.dproj'), DbA));
  var After: TCfRun:= TT3s5.RunCycles(FFx, DbA, 'a-after', []);
  var GAct: string:= TT3s5.Groups(TT3s5.Split(After.Text));
  var GPred: string:= TT3s5.Groups(TT3s5.Predicted(BlkA));
  FRec.Add('a12 `cycles` prints 2 groups, [4] and [3], as the plan predicts',
    C4Rx(GAct, '(^| )2 circular unit group') and C4Rx(GAct, '\[4\] ') and C4Rx(GAct, '\[3\] ') and (not C4Rx(GAct, '\[2\] ')) and SameText(GAct, GPred),
    'actual [' + GAct + '] predicted [' + GPred + ']');
end;

procedure TR2.RunBtoE;
begin
  var Fx: string:= TDLPaths.Repo('tests\fixtures\cyclefix');
  var Clean: TArray<TEd>:= [Ed(U, WriteLine, '')];
  var Detail: string;
  // (b) memberwrite + its positive control
  var Vb: TVar:= Variant(TPath.Combine(Fx, 'memberwrite'), 'memberwrite', nil, 'b', FLib);
  FRec.Add('b1 (B1) mechanical: the write becomes a read/write property with a setter (run_cyclefix_b1_memberwrite.ps1)',
    Vb.Ok and SameText(Vb.Dump.Verdict, 'mechanical') and (Vb.Dump.Refusals = '') and
    Vb.Text.Contains('    property LastGage: Integer read GetLastGage write SetLastGage;'), VarDetail(Vb));
  var Vc: TVar:= Variant(TPath.Combine(Fx, 'memberwrite'), 'clean', Clean, 'bc', FLib);
  FRec.Add('b2 positive control: without the write the same pair IS cut by R2 (leaf created)',
    Vc.Ok and Vc.Text.Contains(CutBy) and SameText(Vc.Dump.Verdict, 'mechanical') and
    SameText(string.Join(',', TT3s5.NewUnits(Vc.Blk)), 'DemoGagePort.Untangle') and
    TT3s5.Join(TT3s5.FileEdits(Vc.Blk, 'MemberWrite.dproj'), LF).Contains('<DCCReference Include="DemoGagePort.Untangle.pas"/>'), VarDetail(Vc));
  var Fo: TCfFollow:= TT3s5.Follow(FFx, Vc.PlanFile, 1, FFx.P('clean'));
  FRec.Add('b3 the follower applies it (exit 0)', Fo.ExitCode = 0, 'exit=' + IntToStr(Fo.ExitCode) + ' ' + Fo.Text);
  FRec.Add('b4 re-indexed', Idx(Vc.Dproj, Vc.Db));
  FRec.Add('b5 no cycle remains', NoneLeft(Vc.Db, 'bc-after', Detail), Detail);
  // (c) classmethod
  var Vcm: TVar:= Variant(TPath.Combine(Fx, 'classmethod'), 'classmethod', nil, 'c', FLib);
  FRec.Add('c1 refused: class-method, naming ClassName',
    Vcm.Ok and Vcm.Text.Contains('refused: class-method -- line 54 calls `ClassName` through the class `TDemoGagePort`') and Vcm.Dump.HasKind('class-method'), VarDetail(Vcm));
  // (d) an existing leaf is extended
  var Vd: TVar:= Variant(TPath.Combine(Fx, 'r2extend'), 'r2extend', nil, 'd', FLib);
  FRec.Add('d1 Step 3: DemoGagePort.Untangle already exists and receives the interface; no new unit',
    Vd.Ok and Vd.Text.Contains('- `DemoGagePort.Untangle` already exists (') and Vd.Text.Contains('it receives the interface `IDemoGagePortSurface`') and
    (Length(TT3s5.NewUnits(Vd.Blk)) = 0) and SameText(Vd.Dump.Verdict, 'mechanical'), VarDetail(Vd));
  var LeafTx: string:= TT3s5.Join(TT3s5.FileEdits(Vd.Blk, 'DemoGagePort.Untangle.pas'), LF);
  FRec.Add('d2 the interface goes after line 11 (TDemoGageUnit), inside its type block',
    C4Rx(LeafTx, '(?m)^E\d+\. After line 11 \(`TDemoGageUnit = \(guMillimetre, guInch\);`\), insert:') and
    LeafTx.Contains('  IDemoGagePortSurface = interface') and (not C4Rx(LeafTx, '(?m)^type$')), LeafTx);
  FRec.Add('d3 the leaf gains System.Classes in a new interface uses clause',
    C4Rx(LeafTx, '(?s)After line 7 \(`interface`\), insert:\n```pascal\n\nuses\n  System\.Classes;\n```'));
  Fo:= TT3s5.Follow(FFx, Vd.PlanFile, 1, FFx.P('r2extend'));
  FRec.Add('d4 the follower applies it (exit 0); no second leaf', (Fo.ExitCode = 0) and not TFile.Exists(FFx.P('r2extend\DemoGagePort.Untangle2.pas')),
    'exit=' + IntToStr(Fo.ExitCode) + ' ' + Fo.Text);
  FRec.Add('d5 re-indexed', Idx(Vd.Dproj, Vd.Db));
  FRec.Add('d6 no cycle remains', NoneLeft(Vd.Db, 'd-after', Detail), Detail);
  // (e) an existing leaf that declares nothing: the At=0 anchor
  var Ve: TVar:= Variant(TPath.Combine(Fx, 'r2extend'), 'r2at0', [
    Ed('DemoGagePort.Untangle.pas', 'type' + LF + '  /// <summary>The unit a gage reads in.</summary>' + LF + '  TDemoGageUnit = (guMillimetre, guInch);' + LF + LF, ''),
    Ed('R2Extend.dpr', '    Writeln(''[main] unit '', Ord(guInch));' + LF, '')], 'e', FLib);
  var LeafE: string:= TT3s5.Join(TT3s5.FileEdits(Ve.Blk, 'DemoGagePort.Untangle.pas'), LF);
  FRec.Add('e1 one insert after `interface`, led by the new uses clause, then `type` and the interface',
    Ve.Ok and SameText(Ve.Dump.Verdict, 'mechanical') and
    C4Rx(LeafE, '(?s)^E1\. After line 7 \(`interface`\), insert:\n```pascal\n\nuses\n  System\.Classes;\n\ntype\n.*  IDemoGagePortSurface = interface') and
    (not C4Rx(LeafE, '(?m)^E2\.')), LeafE);
  Fo:= TT3s5.Follow(FFx, Ve.PlanFile, 1, FFx.P('r2at0'));
  FRec.Add('e2 the follower applies it (exit 0)', Fo.ExitCode = 0, 'exit=' + IntToStr(Fo.ExitCode) + ' ' + Fo.Text);
  FRec.Add('e3 re-indexed', Idx(Ve.Dproj, Ve.Db));
  FRec.Add('e4 no cycle remains', NoneLeft(Ve.Db, 'e-after', Detail), Detail);
  // the clean pair the refusal kinds of (f) mutate
  TT3s5bTx.NewVariant(FFx, TPath.Combine(Fx, 'memberwrite'), 'clean-src', Clean, FCleanDir);
end;

function TR2.Cases: TArray<TCase>;  // dl:ok method-could-be-static@51e2 -- REVIEWED 2026-12-09 DTEST4F: copied unchanged from the t3s5b twin of the same runner; the checks share script state by design
begin
  var NestedIn: TArray<TEd>:= [Ed(G, 'type' + LF + '  /// <summary>Stand-in for the gage-port form', 'type' + LF + InfoDecl + LF + '  /// <summary>Stand-in for the gage-port form')] + KindMember;
  var HelperTaken: TEd:= Ed(U, LF + 'end.', LF + 'procedure AsDemoGagePortSurface;' + LF + 'begin' + LF + 'end;' + LF + LF + 'end.');
  Result:= [
    Mk('f1', 'class-method', 'line 65 calls `Stamp`, a class method of `TDemoGagePort`', [
      Ed(G, '    procedure ReadGage(const pValue: Integer);', '    procedure ReadGage(const pValue: Integer);' + LF + '    /// <summary>A class method.</summary>' + LF + '    class procedure Stamp;'),
      Ed(G, 'procedure TDemoGagePort.ReadGage(', 'class procedure TDemoGagePort.Stamp;' + LF + 'begin' + LF + 'end;' + LF + LF + 'procedure TDemoGagePort.ReadGage('),
      Ed(U, '    Log.Add(Format(''gage now %d'', [LastGage]));' + LF + '  end;', '    Log.Add(Format(''gage now %d'', [LastGage]));' + LF + '    Stamp;' + LF + '  end;')]),
    Mk('f2', 'construction', 'line 52 constructs `TDemoGagePort`', [Ed(U, AsLine, '  TDemoGagePort.Create(nil).Free;' + LF + AsLine)]),
    Mk('f3', 'class-ref', 'passes the class `TDemoGagePort` as a value', [Ed(U, AsLine, '  if Owner.ClassType = TDemoGagePort then' + LF + '    Exit;' + LF + AsLine)]),
    Mk('f4', 'type-decl', 'declares something of type `TDemoGagePort`', [Ed(U, 'procedure TDemoUIConnect.OnData(Sender: TObject);' + LF + 'begin',
      'procedure TDemoUIConnect.OnData(Sender: TObject);' + LF + 'var' + LF + '  P, Q: TDemoGagePort;' + LF + 'begin' + LF + '  P := nil;' + LF + '  if P <> nil then' + LF + '    Exit;')]),
    Mk('f5', 'type-cast', 'casts to `TDemoGagePort`', [Ed(U, '  if not (Sender is TDemoGagePort) then' + LF + '    Exit;' + LF,
      '  if not (Sender is TDemoGagePort) then' + LF + '    Exit;' + LF + '  if TDemoGagePort(Sender) = nil then' + LF + '    Exit;' + LF)]),
    Mk('f6', 'other-ref', 'uses `GDemoGageCount`', [Ed(G, 'type' + LF + '  /// <summary>Stand-in for the gage-port form',
      'var' + LF + '  GDemoGageCount: Integer = 0;' + LF + LF + 'type' + LF + '  /// <summary>Stand-in for the gage-port form'),
      Ed(U, AsLine, '  if GDemoGageCount > 0 then' + LF + '    Exit;' + LF + AsLine)]),
    Mk('f7', 'with-member', '`Free` is a method of the library ancestor', [Ed(G, '  TDemoGagePort = class(TComponent)' + LF + '  private',
      '  TDemoGageAux = class(TComponent)' + LF + '  end;' + LF + LF + '  TDemoGagePort = class(TComponent)' + LF + '  private'),
      Ed(U, '  with Sender as TDemoGagePort do', '  with Sender as TDemoGageAux do' + LF + '  with Sender as TDemoGagePort do'), Ed(U, DataLine, DataLine + LF + '    Free;')]),
    Mk('f8', 'qualified-ref', 'names `TDemoGagePort` qualified by its unit', [Ed(U, '  if not (Owner is TDemoGagePort) then', '  if not (Owner is DemoGagePort.TDemoGagePort) then')]),
    Mk('f8b', 'qualified-ref', 'names `TDemoGagePort` qualified by its unit', [Ed(U, AsLine, '  if Owner.ClassType = DemoGagePort.TDemoGagePort then' + LF + '    Exit;' + LF + AsLine)]),
    Mk('f9', 'member-unsupported', '`TDemoGagePort.Lines` is an indexed property this plan cannot carry', [
      Ed(G, PropLine, PropLine + LF + '    /// <summary>One log line.</summary>' + LF + '    property Lines[pIndex: Integer]: string read GetLine; default;'),
      Ed(G, FieldLine, FieldLine + LF + '    function GetLine(pIndex: Integer): string;'), Ed(U, DataLine, '    Log.Add(''data '' + InBuf + Lines[0]);')]),
    Mk('f10', 'duplicate-identifier', '`TDemoGagePort` already declares `GetLog`', [Ed(G, '    procedure ReadGage(const pValue: Integer);',
      '    procedure ReadGage(const pValue: Integer);' + LF + '    /// <summary>Already there.</summary>' + LF + '    function GetLog: TStrings;')]),
    Mk('f12', 'manual-edit', 'the heritage of `TDemoGagePort` is not on its declaration line', [Ed(G, '  TDemoGagePort = class(TComponent)', '  TDemoGagePort = class(TComponent,' + LF + '    IUnknown')]),
    Mk('f13', 'no-iinterface', 'no ancestor of `TDemoGagePort` implements IInterface', [Ed(G, '  TDemoGagePort = class(TComponent)', '  TDemoGagePort = class(TObject)')]),
    Mk('f14', 'ref-counted', 'descends from `TInterfacedObject`, which counts references', [Ed(G, '  TDemoGagePort = class(TComponent)', '  TDemoGagePort = class(TInterfacedObject)')]),
    Mk('f15', 'receiver-unknown', 'the static type of `GetOwner`', [Ed(U, AsLine, '  with GetOwner as TDemoGagePort do'), HelperTaken]),
    Mk('f17', 'with-member', '`Free` is a method of the library ancestor `TObject`', [Ed(U, DataLine, DataLine + LF + '    Free;')]),
    Mk('f18', 'ancestry-unknown', 'the ancestry of `TDemoGagePort` stops at `TComponent`', [Ed(U, Guarded, ''), Ed(U, 'Sender: TObject', 'Sender: TComponent')], True),
    Mk('f19', 'leaf-uses-cycle', '`TDemoGageUnit`, the type of `TDemoGagePort.GageUnit`, is declared in `demogageport`', [
      Ed(G, 'type' + LF + '  /// <summary>Stand-in', 'type' + LF + '  /// <summary>Units.</summary>' + LF + '  TDemoGageUnit = (guMm, guInch);' + LF + LF + '  /// <summary>Stand-in'),
      Ed(G, FieldLine, FieldLine + LF + '    FUnit: TDemoGageUnit;'), Ed(G, PropLine, PropLine + LF + '    property GageUnit: TDemoGageUnit read FUnit;'),
      Ed(U, '    Log.Add(Format(''gage now %d'', [LastGage]));', '    Log.Add(Format(''gage now %d %d'', [LastGage, Ord(GageUnit)]));')]),
    Mk('f20', 'type-unresolved', 'which unit declares `TNoSuchGauge`', GaugeOf('TNoSuchGauge')),
    Mk('f21', 'edge-still-used', 'still uses `DemoGagePort`: `LastGage`', [Ed(G, '  end;' + LF + LF + 'implementation',
      '  end;' + LF + LF + '/// <summary>A routine named like the member.</summary>' + LF + 'function LastGage: Integer;' + LF + LF + 'implementation')]),
    Mk('f22', 'leaf-uses-cycle', '`TDemoGageInfo.TKind`, the type of `TDemoGagePort.Kind`, is declared in `demogageport`', NestedIn),
    Mk('f24', 'exception-semantics', 'line 51 casts with `as TDemoGagePort` without an `is` guard', [Ed(U, Guarded, TryUnguarded), HelperTaken])];
end;

procedure TR2.RunF;
begin
  for var C: TCase in Cases do
  begin
    var V: TVar:= Variant(FCleanDir, 'v-' + C.Id, C.Edits, 'v-' + C.Id, (if C.Stub then FStub else FLib));
    FRec.Add(C.Id + ' refused: ' + C.Kind + ' (' + C.Needle + ')',
      V.Ok and SameText(V.Dump.Verdict, 'refused') and V.Dump.HasKind(C.Kind) and V.Text.Contains('refused: ' + C.Kind + ' -- ') and V.Text.Contains(C.Needle),
      VarDetail(V) + ' ok=' + BoolToStr(V.Ok, True));
  end;
end;

procedure TR2.RunFControls;
begin
  var Fx: string:= TDLPaths.Repo('tests\fixtures\cyclefix');
  var NestedOut: TArray<TEd>:= [
    Ed('DemoGageKinds.pas', '<new>', 'unit DemoGageKinds;' + LF + LF + '// E18 T6 fix round 1 variant: a unit outside the cycle that declares a nested type.' + LF + LF +
      'interface' + LF + LF + 'type' + LF + InfoDecl + LF + 'implementation' + LF + LF + 'end.' + LF),
    Ed(G, ClassUsesType, '  System.Classes,' + LF + '  DemoGageKinds;' + LF + LF + 'type'),
    Ed('MemberWrite.dpr', DprLine, '  DemoGageKinds in ''DemoGageKinds.pas'',' + LF + DprLine),
    Ed('MemberWrite.dproj', DprojLine, '        <DCCReference Include="DemoGageKinds.pas"/>' + LF + DprojLine)] + KindMember;
  var V23: TVar:= Variant(TPath.Combine(Fx, 'memberwrite'), 'v-f23', [Ed(U, WriteLine, '')] + NestedOut, 'v-f23', FLib);
  FRec.Add('f23 a nested member type declared OUTSIDE the cycle: cut, the leaf uses its owner unit DemoGageKinds (never `uses TDemoGageInfo`)',
    Mech(V23) and C4Rx(V23.Text, LeafHeadRx + 'System\.Classes,\n  DemoGageKinds;') and
    (not C4Rx(V23.Text, '(?m)^  TDemoGageInfo[;,]$')) and V23.Text.Contains('    property Kind: TDemoGageInfo.TKind read GetKind;'), VarDetail(V23));
  var V25: TVar:= Variant(FCleanDir, 'v-f25', [Ed(U, Guarded, '  if not (Owner is TDemoGagePort) then' + LF + '    Exit;' + LF + TryUnguarded)], 'v-f25', FLib);
  FRec.Add('f25 control for f24: EInvalidCast handled, but every `as` follows its `is` guard -- still cut', Mech(V25) and V25.Text.Contains(CutBy), VarDetail(V25));
  var V24h: TVar:= Variant(FCleanDir, 'v-f24h', [Ed(U, Guarded, TryUnguarded)], 'v-f24h', FLib);
  FRec.Add('f24h EInvalidCast handled, unguarded `as`: cut through AsDemoGagePortSurface',
    Mech(V24h) and V24h.Text.Contains('with AsDemoGagePortSurface(Owner) do'), VarDetail(V24h));
  var VC1: TVar:= Variant(FCleanDir, 'v-f16c1', [Ed(G, '  TDemoGagePort = class(TComponent)' + LF + '  private',
    '  TDemoGageBase = class(TComponent, IInterface)' + LF + '  end;' + LF + LF + '  TDemoGagePort = class(TDemoGageBase)' + LF + '  private')], 'v-f16c1', FLib);
  FRec.Add('f16c1 (C1) the cast-unseen walk continues past the cycle ancestor: cut, no cast-unseen', Mech(VC1) and not VC1.Dump.HasKind('cast-unseen'), VarDetail(VC1));
  FRec.Add('f16c1 (C1) the receiver is cast through TComponent, never through TDemoGageBase (a class of the cycle)',
    C4Rx(VC1.Text, 'TComponent\(Sender\) as IDemoGagePortSurface') and not C4Rx(VC1.Text, 'TDemoGageBase\('));
  var V26: TVar:= ClassesVariant('v-f26', 'System.Classes.TStrings', nil);
  FRec.Add('f26 a dotted unit-qualified signature type `System.Classes.TStrings`: cut, the leaf uses System.Classes (never `uses System`)',
    Mech(V26) and C4Rx(V26.Text, LeafHeadRx + 'System\.Classes;') and (not C4Rx(V26.Text, NoUsesSystemRx)) and
    V26.Text.Contains('property Log: System.Classes.TStrings read GetLog;'), VarDetail(V26));
  var V26n: TVar:= ClassesVariant('v-f26n', 'System.Classes.TNoSuchInClasses', nil);
  FRec.Add('f26n a dotted type the library does not declare: cut, the leaf uses System.Classes via the uses entry `Classes` (never `uses System`)',
    Mech(V26n) and C4Rx(V26n.Text, LeafHeadRx + 'System\.Classes;') and (not C4Rx(V26n.Text, NoUsesSystemRx)), VarDetail(V26n));
end;

procedure TR2.RunFQualified;
begin
  var SubUnit: string:= 'unit DemoGage.Kinds;' + LF + LF + '// T6-follow fix round 1 variant: a dotted project unit outside the cycle.' + LF + LF + 'interface' + LF + LF +
    'type' + LF + '  /// <summary>How a reading is scaled.</summary>' + LF + '  TGageScale = (gsPlain, gsScaled);' + LF + LF + 'implementation' + LF + LF + 'end.' + LF;
  var V27: TVar:= Variant(TDLPaths.Repo('tests\fixtures\cyclefix\memberwrite'), 'v-f27', [Ed(U, WriteLine, ''), Ed('DemoGage.Kinds.pas', '<new>', SubUnit),
    Ed(G, ClassUsesType, '  System.Classes,' + LF + '  DemoGage.Kinds;' + LF + LF + 'type'),
    Ed('MemberWrite.dpr', DprLine, '  DemoGage.Kinds in ''DemoGage.Kinds.pas'',' + LF + DprLine),
    Ed('MemberWrite.dproj', DprojLine, '        <DCCReference Include="DemoGage.Kinds.pas"/>' + LF + DprojLine),
    Ed(G, FieldLine, FieldLine + LF + '    FScale: DemoGage.Kinds.TGageScale;'),
    Ed(G, PropLine, PropLine + LF + '    /// <summary>The scaling.</summary>' + LF + '    property Scale: DemoGage.Kinds.TGageScale read FScale;'),
    Ed(U, DataLine, '    Log.Add(''data '' + InBuf + IntToStr(Ord(Scale)));')], 'v-f27', FLib);
  FRec.Add('f27 a type of a dotted PROJECT unit `DemoGage.Kinds.TGageScale` (whole dotted prefix is a project stem): cut, the leaf uses DemoGage.Kinds (never `uses DemoGage`)',
    Mech(V27) and C4Rx(V27.Text, LeafHeadRx + 'System\.Classes,\n  DemoGage\.Kinds;') and
    (not C4Rx(V27.Text, '(?m)^  DemoGage[;,]\r?$')) and V27.Text.Contains('property Scale: DemoGage.Kinds.TGageScale read GetScale;'), VarDetail(V27));
  var V28: TVar:= Variant(FCleanDir, 'v-f28', GaugeOf('System.NoSuchUnit.TNoSuchGauge'), 'v-f28', FLib);
  FRec.Add('f28 an unresolvable dotted type `System.NoSuchUnit.TNoSuchGauge`: refused unresolved-qualified-type',
    V28.Ok and SameText(V28.Dump.Verdict, 'refused') and V28.Dump.HasKind('unresolved-qualified-type') and
    V28.Text.Contains('refused: unresolved-qualified-type -- ') and (not C4Rx(V28.Text, NoUsesSystemRx)), VarDetail(V28));
  var StubUnit: string:= 'unit DemoStubs;' + LF + LF + '// T6-follow variant: project stand-ins so the ancestry is complete without a platform library.' + LF + LF +
    'interface' + LF + LF + 'type' + LF + '  TObject = class' + LF + '  end;' + LF + LF + '  TComponent = class(TObject)' + LF + '  end;' + LF + LF + 'implementation' + LF + LF + 'end.' + LF;
  var V26x: TVar:= Variant(FCleanDir, 'v-f26x', [
    Ed(U, 'procedure TDemoUIConnect.Attach;' + LF + 'begin' + LF + Guarded + 'end;', 'procedure TDemoUIConnect.Attach;' + LF + 'begin' + LF + 'end;'),
    Ed(U, 'Sender: TObject', 'Sender: TComponent'), Ed('DemoStubs.pas', '<new>', StubUnit),
    Ed(G, ClassUsesType, '  Classes,' + LF + '  DemoStubs;' + LF + LF + 'type'), Ed(G, LogProp, '    property Log: System.Classes.TStrings read FLog;'),
    Ed('MemberWrite.dpr', DprLine, '  DemoStubs in ''DemoStubs.pas'',' + LF + DprLine),
    Ed('MemberWrite.dproj', DprojLine, '        <DCCReference Include="DemoStubs.pas"/>' + LF + DprojLine)], 'v-f26x', 'none');
  FRec.Add('f26x --library-db none, a parameter receiver: cut, the leaf uses System.Classes (never `uses System`)',
    Mech(V26x) and C4Rx(V26x.Text, LeafHeadRx + 'System\.Classes;') and (not C4Rx(V26x.Text, NoUsesSystemRx)) and
    V26x.Text.Contains('property Log: System.Classes.TStrings read GetLog;'), VarDetail(V26x));
  var MyCoDproj: TEd:= Ed('MemberWrite.dproj', '<DCC_Namespace>System;Xml;', '<DCC_Namespace>MyCo;System;Xml;');
  var V29: TVar:= ClassesVariant('v-f29', 'MyCo.Classes.TNoSuchInClasses', [MyCoDproj]);
  FRec.Add('f29 DCC_Namespace=MyCo: `MyCo.Classes.TNoSuchInClasses` (uses Classes) is the unit MyCo.Classes: cut, the leaf uses it',
    Mech(V29) and C4Rx(V29.Text, LeafHeadRx + 'MyCo\.Classes;'), VarDetail(V29));
  var V29c: TVar:= ClassesVariant('v-f29c', 'MyCo.Classes.TNoSuchInClasses', nil);
  FRec.Add('f29c control: the same without MyCo in DCC_Namespace is refused (MyCo is no unit scope)', V29c.Ok and SameText(V29c.Dump.Verdict, 'refused'), VarDetail(V29c));
  var V30: TVar:= Variant(FCleanDir, 'v-f30', GaugeOf('MyCo.NoSuchUnit.TNoSuchGauge') + [MyCoDproj], 'v-f30', FLib);
  FRec.Add('f30 DCC_Namespace=MyCo: an unresolvable `MyCo.NoSuchUnit.TNoSuchGauge` refuses unresolved-qualified-type',
    V30.Ok and SameText(V30.Dump.Verdict, 'refused') and V30.Dump.HasKind('unresolved-qualified-type'), VarDetail(V30));
  FRec.Add('a13 the demo plan names the exception change of `as` (EInvalidCast -> EIntfCastError)',
    FTxA.Contains('a failed `as IDemoGagePortSurface` raises EIntfCastError, not EInvalidCast'));
end;

procedure TR2.RunIGH;
begin
  // (i) --library-db none opens no library
  var DemoI: string:= TT3s5.Tree(FFx, 'circular-demo', 'circular-demo-i', True);
  var DbI: string:= FFx.P('demo-i.sqlite');
  Idx(TPath.Combine(DemoI, 'CircularDemo.dproj'), DbI);
  var PlI: TCfRun:= TT3s5.RunCycles(FFx, DbI, 'i', ['--plan', '--library-db', 'none']);
  FRec.Add('i1 `--library-db none`: exit 0, the note says no library, no "reads class ancestry from" line',
    (PlI.ExitCode = 0) and PlI.ErrText.Contains('reads no platform library (--library-db none)') and not PlI.ErrText.Contains('reads class ancestry from'),
    TT3s5.Join(TT3s5.Split(PlI.ErrText.Trim), ' | '));
  FRec.Add('i2 and cycle 2 is refused, as without a library',
    SameText(PlI.Cycle(DemoCycle).Verdict, 'refused') and TT3s5.Join(TT3s5.Block(PlI.Text, DemoCycle), LF).Contains(RefusedClass), PlI.Cycle(DemoCycle).Detail);
  FRec.Add('i3 control: with a library given the note names it', FErrA.Contains('reads class ancestry from ' + FLib), TT3s5.Join(TT3s5.Split(FErrA.Trim), ' | '));
  // (g) the stub library, (h) a missing --library-db
  var DemoG: string:= TT3s5.Tree(FFx, 'circular-demo', 'circular-demo-g', True);
  var DbG: string:= FFx.P('demo-g.sqlite');
  FRec.Add('g0 a fresh demo copy indexed', Idx(TPath.Combine(DemoG, 'CircularDemo.dproj'), DbG));
  var Pg: TCfRun:= Plan(DbG, 'g', FStub);
  FRec.Add('g1 with the stub library cycle 2 is refused, not cut (the library is what makes it mechanical)',
    SameText(Pg.Cycle(DemoCycle).Verdict, 'refused') and TT3s5.Join(TT3s5.Block(Pg.Text, DemoCycle), LF).Contains(RefusedClass), Pg.Cycle(DemoCycle).Detail);
  var Ph: TCfRun:= TT3s5.RunCycles(FFx, DbG, 'h', ['--plan', '--library-db', FFx.P('no-such-library.sqlite')]);
  FRec.Add('h1 an explicit --library-db that does not exist: exit 2, ERROR', (Ph.ExitCode = 2) and Ph.Text.Contains('ERROR: library database not found'),
    'exit=' + IntToStr(Ph.ExitCode));
end;

procedure TR2.Run;
begin
  RunSetup;
  RunA;
  RunBtoE;
  RunF;
  RunFControls;
  RunFQualified;
  RunIGH;
end;

procedure TDLT4fs11CyclefixR2Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  if not TS11Lib.Available(True) then
    Exit;
  var Stamp0: string:= TS11Lib.Stamp;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs11-r2');
  try
    var Run: TR2:= TR2.Create(Fx, FRec);
    try
      Run.Run;
    finally
      Run.Free;
    end;
  finally
    Fx.Free;
  end;
  var Stamp1: string:= TS11Lib.Stamp;
  FRec.Add('z1 the real library DBs are unchanged (size + mtime)', Stamp0 = Stamp1, 'before [' + Stamp0 + '] after [' + Stamp1 + ']');
end;

procedure TDLT4fs11CyclefixR2Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs11CyclefixR2Test.T1CyclefixR2FullCheck(const pId: string);
begin
  if not TS11Lib.Available(True) then
    Assert.Pass('SKIP: no platform library DB at ' + TS11Lib.Source(True));
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1CyclefixR2FullCheck', [
    's0 the platform library was copied into the scratch dir', 's1 a stub library (one empty unit) was indexed',
    'a0 demo indexed', 'a1 cycles --plan exit 0', 'a2 Steps 3-4 of cycle 2 equal the oracle (code lines; GUID by pattern)',
    'a2c positive control: a one-line oracle change is detected', 'a3 the GUID is MD5(`DemoGagePort.Untangle.IDemoGagePortSurface`) as {8-4-4-4-12}',
    'a4 the plan of cycle 2 is mechanical, no refusal (plan dump)', 'a5 line 57 (Sender: TObject) is cast through TComponent',
    'a6 line 49 (Owner: TComponent) is cast as is', 'a7 the follower applies cycle 2 (exit 0)',
    'a8 DemoGagePort.Untangle carries the interface with read-only properties', 'a9 TDemoGagePort implements it (heritage + getter bodies)',
    'a10 the code of DemoUIConnect no longer names DemoGagePort or TDemoGagePort', 'a11 re-indexed',
    'a12 `cycles` prints 2 groups, [4] and [3], as the plan predicts',
    'b1 (B1) mechanical: the write becomes a read/write property with a setter (run_cyclefix_b1_memberwrite.ps1)',
    'b2 positive control: without the write the same pair IS cut by R2 (leaf created)', 'b3 the follower applies it (exit 0)', 'b4 re-indexed', 'b5 no cycle remains',
    'c1 refused: class-method, naming ClassName',
    'd1 Step 3: DemoGagePort.Untangle already exists and receives the interface; no new unit',
    'd2 the interface goes after line 11 (TDemoGageUnit), inside its type block', 'd3 the leaf gains System.Classes in a new interface uses clause',
    'd4 the follower applies it (exit 0); no second leaf', 'd5 re-indexed', 'd6 no cycle remains',
    'e1 one insert after `interface`, led by the new uses clause, then `type` and the interface', 'e2 the follower applies it (exit 0)', 'e3 re-indexed',
    'e4 no cycle remains',
    'f1 refused: class-method (line 65 calls `Stamp`, a class method of `TDemoGagePort`)',
    'f2 refused: construction (line 52 constructs `TDemoGagePort`)',
    'f3 refused: class-ref (passes the class `TDemoGagePort` as a value)',
    'f4 refused: type-decl (declares something of type `TDemoGagePort`)',
    'f5 refused: type-cast (casts to `TDemoGagePort`)',
    'f6 refused: other-ref (uses `GDemoGageCount`)',
    'f7 refused: with-member (`Free` is a method of the library ancestor)',
    'f8 refused: qualified-ref (names `TDemoGagePort` qualified by its unit)',
    'f8b refused: qualified-ref (names `TDemoGagePort` qualified by its unit)',
    'f9 refused: member-unsupported (`TDemoGagePort.Lines` is an indexed property this plan cannot carry)',
    'f10 refused: duplicate-identifier (`TDemoGagePort` already declares `GetLog`)',
    'f12 refused: manual-edit (the heritage of `TDemoGagePort` is not on its declaration line)',
    'f13 refused: no-iinterface (no ancestor of `TDemoGagePort` implements IInterface)',
    'f14 refused: ref-counted (descends from `TInterfacedObject`, which counts references)',
    'f15 refused: receiver-unknown (the static type of `GetOwner`)',
    'f17 refused: with-member (`Free` is a method of the library ancestor `TObject`)',
    'f18 refused: ancestry-unknown (the ancestry of `TDemoGagePort` stops at `TComponent`)',
    'f19 refused: leaf-uses-cycle (`TDemoGageUnit`, the type of `TDemoGagePort.GageUnit`, is declared in `demogageport`)',
    'f20 refused: type-unresolved (which unit declares `TNoSuchGauge`)',
    'f21 refused: edge-still-used (still uses `DemoGagePort`: `LastGage`)',
    'f22 refused: leaf-uses-cycle (`TDemoGageInfo.TKind`, the type of `TDemoGagePort.Kind`, is declared in `demogageport`)',
    'f24 refused: exception-semantics (line 51 casts with `as TDemoGagePort` without an `is` guard)',
    'f23 a nested member type declared OUTSIDE the cycle: cut, the leaf uses its owner unit DemoGageKinds (never `uses TDemoGageInfo`)',
    'f25 control for f24: EInvalidCast handled, but every `as` follows its `is` guard -- still cut',
    'f24h EInvalidCast handled, unguarded `as`: cut through AsDemoGagePortSurface',
    'f16c1 (C1) the cast-unseen walk continues past the cycle ancestor: cut, no cast-unseen',
    'f16c1 (C1) the receiver is cast through TComponent, never through TDemoGageBase (a class of the cycle)',
    'f26 a dotted unit-qualified signature type `System.Classes.TStrings`: cut, the leaf uses System.Classes (never `uses System`)',
    'f26n a dotted type the library does not declare: cut, the leaf uses System.Classes via the uses entry `Classes` (never `uses System`)',
    'f27 a type of a dotted PROJECT unit `DemoGage.Kinds.TGageScale` (whole dotted prefix is a project stem): cut, the leaf uses DemoGage.Kinds (never `uses DemoGage`)',
    'f28 an unresolvable dotted type `System.NoSuchUnit.TNoSuchGauge`: refused unresolved-qualified-type',
    'f26x --library-db none, a parameter receiver: cut, the leaf uses System.Classes (never `uses System`)',
    'f29 DCC_Namespace=MyCo: `MyCo.Classes.TNoSuchInClasses` (uses Classes) is the unit MyCo.Classes: cut, the leaf uses it',
    'f29c control: the same without MyCo in DCC_Namespace is refused (MyCo is no unit scope)',
    'f30 DCC_Namespace=MyCo: an unresolvable `MyCo.NoSuchUnit.TNoSuchGauge` refuses unresolved-qualified-type',
    'a13 the demo plan names the exception change of `as` (EInvalidCast -> EIntfCastError)',
    'i1 `--library-db none`: exit 0, the note says no library, no "reads class ancestry from" line',
    'i2 and cycle 2 is refused, as without a library', 'i3 control: with a library given the note names it',
    'g0 a fresh demo copy indexed', 'g1 with the stub library cycle 2 is refused, not cut (the library is what makes it mechanical)',
    'h1 an explicit --library-db that does not exist: exit 2, ERROR', 'z1 the real library DBs are unchanged (size + mtime)']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs11CyclefixR2Test);

end.
