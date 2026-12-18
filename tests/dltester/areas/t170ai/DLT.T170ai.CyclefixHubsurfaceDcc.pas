unit DLT.T170ai.CyclefixHubsurfaceDcc;

/// <summary>Twin of run_cyclefix_hubsurface_dcc.ps1 (lane 148 HP2, spec 2026-11-08-hub-scc-phased P2): recipe R3 `cycles --plan --hub-surface`
/// on a hub-shaped circular group (fixture tests\fixtures\cyclefix\hubsurface: HubMain owns the global HubMainForm, three spokes read it,
/// HubMain calls them back): the plan names the surface and predicts the break, a dry run writes nothing, `--apply` writes HubMain.Hub.pas and
/// the applied copy builds and prints the same, what R3 must refuse (with / FreeAndNil / designer-field write / var parameter / ancestor member
/// without a library / signature in the cycle / init order / two hubs) is refused and only where it is, the 1.51 default asks R3 first, and
/// `--causes --format json --hub-surface` carries R3's fix object.</summary>
/// <remarks>Check for check with the runner (51 checks; p5 and p6 need the platform library DB and pass with a note without it, as the runner
/// prints a SKIP line for them). Every patch of the runner is replayed with the same anchor text; msbuild through TT4e6.GatedBat, `--apply`
/// through TT4eDcc.GatedRun, the other engine calls through the engine exe in a TT4e6Fx scratch folder. A SKIP of the runner (no rsvars.bat)
/// passes every test with its SKIP text. Category t170ai.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_hubsurface_dcc.ps1 twin.</summary>
  [TestFixture]
  [Category('t170ai')]
  TDLT170aiCyclefixHubsurfaceDccTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T170aiCyclefixHubsurfaceDccCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Hash,
  System.Generics.Collections,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e6.Common,
  DLT.T170ai.Common;

type
  /// <summary>New-Proj's result.</summary>
  THsProj = record
    Root: string;
    Dproj: string;
    Db: string;
    Name: string;
  end;

  /// <summary>Get-HubPlan's result.</summary>
  THsRes = record
    Exit: Integer;
    Out: string;
  end;

  /// <summary>The runner's script state.</summary>
  THubSurface = class  // dl:ok high-response@f1cc -- REVIEWED 2026-12-18 TESTCONVAI: the twin replays the runner script check for check in the runner order, so splitting it or sharing helpers would separate a check from the runner step it mirrors
  strict private
    FFx: TT4e6Fx;
    FRec: TC4Rec;
    FN: Integer;
    function Proj(const pFix, pName: string; const pPatch: TProc<string> = nil): THsProj;  // dl:ok default-parameter@3c01 -- REVIEWED 2026-12-18 TESTCONVAI: test helper, every caller is in this class; mirrors the runner's New-Proj
    function Plan(const pP: THsProj; const pExtra: array of string; const pLib: string = 'none'; pApply: Boolean = False): THsRes;  // dl:ok default-parameter@3c02, boolean-flag-parameter@3c02 -- REVIEWED 2026-12-18 TESTCONVAI: test helper mirroring Get-HubPlan; the flag routes --apply through the dcc gate
    function Raw(const pArgs: array of string; out pExit: Integer; pOutOnly: Boolean): string;
    function Cycles(const pP: THsProj): string;
    function Built(const pP: THsProj; out pErrors: string): Boolean;
    function Prog(const pP: THsProj): string;
    function Src(const pP: THsProj; const pFile: string): string;
    function SrcHash(const pRoot: string): string;
    procedure Bare(pRoot: string);
    procedure Stamp(pRoot: string);
    procedure Anc(pRoot: string);
    procedure WithC(pRoot: string);
  public
    /// <summary>Binds the scratch folder and the recorder.</summary>
    constructor Create(pFx: TT4e6Fx; pRec: TC4Rec);
    /// <summary>Runs h, n, a, p, q and d groups in the runner's order.</summary>
    procedure Run;
  end;

const
  LF = #10;
  C_NO_HUB = '--no-hub-surface';
  SPOKE_C = 'HubSpokeC.pas';
  SPOKE_B = 'HubSpokeB.pas';
  SPOKE_A = 'HubSpokeA.pas';
  LOG_ADD = '  hubMainForm.log.Add(';
  COUNTER_INC = '  HubMainForm.Counter:= HubMainForm.Counter + 1;';
  READY_IF = '  if HubMainForm.Ready';
  ID_H0 = 'h0 control: --plan --no-hub-surface prints no R3 block, the planner''s own plan';
  ID_H0B = 'h0b default: --plan asks R3 first -- the hub group gets R3 in place of Part A, and the way back is named   (RED on 1.50.0: the planner''s plan)';
  ID_A1 = 'a1 P4: Assigned(HubMainForm) -> Assigned(HubMainHub), 3 rewritten, the group breaks   (RED on 1.48.0: bare-use)';
  ID_A21 = 'a2.1 P4: 2 bare values through HubMainHubAsForm, AsForm: TComponent on the surface, the group breaks   (RED on 1.48.0: bare-use)';
  ID_P1 = 'p1 a spoke calling a hub routine: HubStamp inverted (R1), 3 cut, the group breaks   (RED on 1.48.0: kept by HubStamp)';
  ID_P5 = 'p5 with the library: TComponent.Tag (property, rw) and HasParent (method) are on the surface, 0 refused   (RED on 1.48.0: member-unsupported)';
  ID_Q1 = 'q1 --plan --hub-surface: the playbook header, the P1 hub block and R3 for the hub group, no Part A for it   (RED on 1.48.0: R3 only, no playbook)';
  ID_Q3 = 'q3 --causes --format json --hub-surface: the fix object is R3''s (part r3, available, 3 cut edges, its commands)   (RED on 1.48.0: exit 2)';
  ID_D1 = 'd1 default, a knot R3 refuses: no note, byte-identical to --no-hub-surface (its Fix it commands minus the flag)';
  ID_D2 = 'd2 default, a hub group R3 plans but cannot break (control: --hub-surface shows "the group stays"): the planner''s plan, byte-identical to --no-hub-surface (its Fix it commands minus the flag)';

function Ids: TArray<string>;
begin
  Result:= [ID_H0, ID_H0B, 'h1.1 exit 0', 'h1.2 the R3 block names the surface', 'h1.3 IHubMainHub in the new unit HubMain.Hub, global HubMainHub',
    'h1.4 4 members: Log read-only, Counter read/write, Note + Ready methods', 'h1.5 3 spokes rewritten, 0 refused', 'h1.6 3 edges cut',
    'h1.7 prediction: the group breaks', 'h1.8 the interface text: property Log read-only, Counter read/write, Note with its default',
    'a0 control: no bare use -> no AsForm on the surface, no P4 line', 'h1.9 dry run: nothing written', 'h2.0 untouched copy builds',
    'h2.1 --apply: exit 0, written', 'h2.2 the applied copy builds (independent msbuild)', 'h2.3 stdout is byte-identical to the untouched build',
    'h2.4 HubSpokeB: receivers rewritten, comment and string literal untouched, uses HubMain.Hub only',
    'h2.5 HubSpokeC: a lower-case receiver is rewritten too', 'h2.8 HubSpokeA: Inc / Dec on an Integer field become assignments through the surface',
    'h2.6 HubMain: heritage, interface uses, hand-over', 'h2.7 backups written', 'h3 no cycle after a re-index', ID_A1,
    'n1 with HubMainForm do refuses that spoke (with-member), 2 others rewritten, the group stays', 'n1b FreeAndNil(HubMainForm): member-write, passed by reference',
    ID_A21, 'a2.2 --apply with the bare uses: both copies build, stdout byte-identical (owner THubMain)',
    'a2.3 spoke C: Assigned(HubMainHub), HubMainHubAsForm twice, uses HubMain.Hub only; HubMain implements HubGetAsForm', 'a2.4 no cycle after a re-index',
    'n2 a write to a designer field: member-write', 'n3 Inc(HubMainForm.Mark) on a Char: member-write, var parameter', ID_P1,
    'p2.1 --apply with the routine: exit 0, untouched + applied copies build', 'p2.2 stdout byte-identical, the stamp still printed through the pointer',
    'p2.3 spoke C calls the pointer and uses HubMain.Hub only; HubMain assigns it in initialization', 'p2.4 no cycle after a re-index',
    'p3 control: a call from the spoke''s initialization keeps the edge (init-order), the group stays',
    'p4 control: a routine whose signature names a class of the cycle is refused signature-in-cycle and keeps its spoke''s edge',
    'n5 an ancestor member (Tag): refused member-unsupported, only spoke A refused', ID_P5,
    'p6 --apply with the ancestor members: both copies build, stdout byte-identical',
    'n6 a two-unit knot: not-hub-shaped (2 hubs), exit 1, nothing written', ID_Q1, 'q2 control: a knot R3 refuses gets the note and the planner''s own plan',
    ID_Q3, 'q4 control: without --hub-surface the fix object is the planner''s (default unchanged)', 'q5 --format json --hub-surface without --causes: exit 2',
    ID_D1, ID_D2, 'd3 --hub-surface with --no-hub-surface: exit 2', 'd4 --plan --apply without --hub-surface writes nothing'];
end;

/// <summary>`ConvertFrom-Json | ForEach-Object { $_ })[0].fix` of the runner: the first group's fix object (a root array) or the root's.</summary>
function ParseFix(const pText: string; out pRoot: TJSONValue): TJSONValue;
begin
  Result:= nil;
  pRoot:= TJSONValue.ParseJSONValue(pText.Trim);
  if pRoot is TJSONArray then
  begin
    if TJSONArray(pRoot).Count > 0 then
      Result:= TJSONArray(pRoot).Items[0].FindValue('fix');
  end
  else if pRoot <> nil then
    Result:= pRoot.FindValue('fix');
end;

function Has(const pText, pLiteral: string): Boolean;
begin
  Result:= pText.Contains(pLiteral);
end;

constructor THubSurface.Create(pFx: TT4e6Fx; pRec: TC4Rec);
begin
  inherited Create;
  FFx:= pFx;
  FRec:= pRec;
end;

function THubSurface.Raw(const pArgs: array of string; out pExit: Integer; pOutOnly: Boolean): string;
begin
  FFx.OutOnly:= pOutOnly;
  try
    var R: TC4Res:= FFx.Run(pArgs);
    pExit:= R.Code;
    Result:= R.Out;
  finally
    FFx.OutOnly:= False;
  end;
end;

function THubSurface.Proj(const pFix, pName: string; const pPatch: TProc<string>): THsProj;
begin
  Inc(FN);
  Result.Root:= FFx.P('p' + FN.ToString);
  TT170ai.CopyFixture('tests\fixtures\cyclefix\' + pFix, Result.Root);
  if Assigned(pPatch) then
    pPatch(Result.Root);
  Result.Name:= pName;
  Result.Dproj:= TPath.Combine(Result.Root, pName + '.dproj');
  Result.Db:= Result.Root + '.sqlite';
  FFx.Run(['index', '--project', Result.Dproj, '--db', Result.Db, '--library-db', 'none']);
end;

function THubSurface.Plan(const pP: THsProj; const pExtra: array of string; const pLib: string; pApply: Boolean): THsRes;
begin
  var A: TArray<string>:= ['cycles', '--plan', '--hub-surface', '--db', pP.Db, '--library-db', pLib];
  for var E: string in pExtra do
    A:= A + [E];
  if pApply then
  begin
    var R: TDLProcResult:= TT4eDcc.GatedRun(TDLPaths.EngineExe, A, FFx.Work);
    Result.Exit:= R.ExitCode;
    Result.Out:= R.Both;
  end
  else
    Result.Out:= Raw(A, Result.Exit, False);
end;

function THubSurface.Cycles(const pP: THsProj): string;
begin
  var X: Integer;
  FFx.Run(['index', '--project', pP.Dproj, '--db', pP.Db, '--library-db', 'none']);
  Result:= Raw(['cycles', '--db', pP.Db, '--library-db', 'none'], X, True);
end;

function THubSurface.Built(const pP: THsProj; out pErrors: string): Boolean;
begin
  Result:= TT170ai.Build(FFx, pP.Root, pP.Dproj, pErrors);
end;

function THubSurface.Prog(const pP: THsProj): string;  // dl:ok method-could-be-static@2170 -- REVIEWED 2026-12-18 TESTCONVAI: the twin replays the runner script check for check in the runner order, so splitting it or sharing helpers would separate a check from the runner step it mirrors
begin
  Result:= TT170ai.ProgramOut(pP.Root, pP.Name);
end;

function THubSurface.Src(const pP: THsProj; const pFile: string): string;  // dl:ok method-could-be-static@38ea -- REVIEWED 2026-12-18 TESTCONVAI: the twin replays the runner script check for check in the runner order, so splitting it or sharing helpers would separate a check from the runner step it mirrors
begin
  Result:= TFile.ReadAllText(TPath.Combine(pP.Root, pFile), TEncoding.ASCII);
end;

function THubSurface.SrcHash(const pRoot: string): string;  // dl:ok method-could-be-static@5761 -- REVIEWED 2026-12-18 TESTCONVAI: the twin replays the runner script check for check in the runner order, so splitting it or sharing helpers would separate a check from the runner step it mirrors
begin
  Result:= '';
  var Files: TArray<string>:= TDirectory.GetFiles(pRoot);
  TArray.Sort<string>(Files);
  for var F: string in Files do
  begin
    var Ext: string:= TPath.GetExtension(F).ToLower;
    if (Ext = '.pas') or (Ext = '.dpr') or (Ext = '.dproj') then
      Result:= Result + TPath.GetFileName(F) + '=' + THashSHA2.GetHashStringFromFile(F) + ';';
  end;
end;

procedure THubSurface.Bare(pRoot: string);
begin
  TT170ai.EditText(TPath.Combine(pRoot, SPOKE_C), 'procedure SpokeC;' + LF + 'begin' + LF, 'procedure ShowOwner(pOwner: TObject);' + LF + 'begin' + LF
    + '  Writeln(''owner '', pOwner.ClassName);' + LF + 'end;' + LF + LF + 'procedure SpokeC;' + LF + 'begin' + LF
    + '  if Assigned(HubMainForm) and (HubMainForm <> nil) then ShowOwner(HubMainForm);' + LF);
end;

procedure THubSurface.Stamp(pRoot: string);
begin
  TT170ai.EditText(TPath.Combine(pRoot, SPOKE_C), LOG_ADD, '  HubStamp(''c'');' + LF + LOG_ADD);
end;

procedure THubSurface.Anc(pRoot: string);
begin
  TT170ai.EditText(TPath.Combine(pRoot, SPOKE_A), COUNTER_INC, '  HubMainForm.Counter:= HubMainForm.Tag + 1;');
  TT170ai.EditText(TPath.Combine(pRoot, SPOKE_B), READY_IF, '  if HubMainForm.HasParent then HubMainForm.Note(''never'', 3);' + LF + READY_IF);
end;

procedure THubSurface.WithC(pRoot: string);
begin
  TT170ai.EditText(TPath.Combine(pRoot, SPOKE_C), LOG_ADD, '  with HubMainForm do' + LF + '    Note(''w'');' + LF + LOG_ADD);
end;

procedure THubSurface.Run;  // dl:ok too-many-exit-points@c169, cyclomatic-complexity@1c37, cognitive-complexity@3a77 -- REVIEWED 2026-12-18 TESTCONVAI: the twin replays the runner script check for check in the runner order, so splitting it or sharing helpers would separate a check from the runner step it mirrors
begin
  var Errs: string;
  var X: Integer;
  var P0: THsProj:= Proj('hubsurface', 'HubSurface');
  var Def: string:= Raw(['cycles', '--plan', '--db', P0.Db, '--library-db', 'none'], X, False);
  var Off: string:= Raw(['cycles', '--plan', C_NO_HUB, '--db', P0.Db, '--library-db', 'none'], X, False);
  var OffCode: Integer:= X;
  FRec.Add(ID_H0, (OffCode = 0) and not C4Rx(Off, 'recipe R3') and C4Rx(Off, 'group|cycle'), Off);
  FRec.Add(ID_H0B, Has(Def, '# Cycle refactoring playbook') and Has(Def, '## Group 1 (4 units): hub-shaped -- recipe R3 in place of Part A / Part B')  // dl:ok boolean-expression-complexity@c242 -- REVIEWED 2026-12-18 TESTCONVAI: the twin replays the runner script check for check in the runner order, so splitting it or sharing helpers would separate a check from the runner step it mirrors
    and Has(Def, '- prediction: the group breaks') and Has(Def, 'cycles --plan --no-hub-surface') and (Def.Replace(Off, '') <> '') and not SameText(Def, Off), Def);
  var H0: string:= SrcHash(P0.Root);
  var R: THsRes:= Plan(P0, []);
  var O: string:= R.Out;
  FRec.Add('h1.1 exit 0', R.Exit = 0, 'exit=' + R.Exit.ToString + ' ' + O);
  FRec.Add('h1.2 the R3 block names the surface', Has(O, '## Group 1 (4 units): hub-surface recipe R3'), O);
  FRec.Add('h1.3 IHubMainHub in the new unit HubMain.Hub, global HubMainHub',
    Has(O, '`THubMain` -> interface `IHubMainHub` in the new unit `HubMain.Hub` (HubMain.Hub.pas), global `HubMainHub`'), O);
  FRec.Add('h1.4 4 members: Log read-only, Counter read/write, Note + Ready methods',
    Has(O, '- surface: 4 of 4 members -- 1 read-only (designer fields), 1 read/write (plain fields), 2 methods'), O);
  FRec.Add('h1.5 3 spokes rewritten, 0 refused', C4Rx(O, '- spokes: 3 rewritten \(\d+ receivers `HubMainForm\.` -> `HubMainHub\.`\), 0 refused'), O);
  FRec.Add('h1.6 3 edges cut', Has(O, '- uses: 3 spokes drop `HubMain` (edge cut); 0 keep it'), O);
  FRec.Add('h1.7 prediction: the group breaks', Has(O, '- prediction: the group breaks'), O);
  FRec.Add('h1.8 the interface text: property Log read-only, Counter read/write, Note with its default', Has(O, 'property Log: TStringList read HubGetLog;')
    and Has(O, 'property Counter: Integer read HubGetCounter write HubSetCounter;') and Has(O, 'procedure Note(const pText: string; pLevel: Integer = 0);')
    and Has(O, 'function Ready: Boolean;'), O);
  FRec.Add('a0 control: no bare use -> no AsForm on the surface, no P4 line', not C4Rx(O, 'AsForm') and not C4Rx(O, 'bare uses \(phase P4\)'), O);
  FRec.Add('h1.9 dry run: nothing written', Has(O, 'dry run: nothing written') and (SrcHash(P0.Root) = H0)
    and not TFile.Exists(TPath.Combine(P0.Root, 'HubMain.Hub.pas')), O);

  var B: THsProj:= Proj('hubsurface', 'HubSurface');
  var B0: Boolean:= Built(B, Errs);
  FRec.Add('h2.0 untouched copy builds', B0, Errs);
  var Out0: string:= Prog(B);
  var P: THsProj:= Proj('hubsurface', 'HubSurface');
  var A: THsRes:= Plan(P, ['--apply']);
  FRec.Add('h2.1 --apply: exit 0, written', (A.Exit = 0) and Has(A.Out, 'written: 4 files + new `HubMain.Hub.pas`'), 'exit=' + A.Exit.ToString + ' ' + A.Out);
  FRec.Add('h2.2 the applied copy builds (independent msbuild)', Built(P, Errs), Errs);
  var Out1: string:= Prog(P);
  FRec.Add('h2.3 stdout is byte-identical to the untouched build', (Out0 <> AI_NO_EXE) and (Out1 = Out0) and C4Rx(Out0, 'C True'),
    'before=[' + Out0 + '] after=[' + Out1 + ']');
  var Sb: string:= Src(P, SPOKE_B);
  FRec.Add('h2.4 HubSpokeB: receivers rewritten, comment and string literal untouched, uses HubMain.Hub only',
    Has(Sb, 'HubMainHub.Note(''B says HubMainForm.Log'', 1);') and Has(Sb, '// HubMainForm.Note in a comment stays')
    and C4Rx(Sb, '(?m)^\s+HubMain\.Hub;') and not C4Rx(Sb, '(?m)^\s+HubMain;'), Sb);
  var Sc: string:= Src(P, SPOKE_C);
  FRec.Add('h2.5 HubSpokeC: a lower-case receiver is rewritten too', Has(Sc, 'HubMainHub.log.Add(''C '' + BoolToStr(HubMainHub.Ready, True));'), Sc);
  var Sa: string:= Src(P, SPOKE_A);
  FRec.Add('h2.8 HubSpokeA: Inc / Dec on an Integer field become assignments through the surface', Has(Sa, 'HubMainHub.Counter:= HubMainHub.Counter + (2);')
    and Has(Sa, 'HubMainHub.Counter:= HubMainHub.Counter - 1;') and not C4Rx(Sa, 'Inc\(|Dec\('), Sa);
  var Hm: string:= Src(P, 'HubMain.pas');
  FRec.Add('h2.6 HubMain: heritage, interface uses, hand-over', Has(Hm, 'class(TComponent, IHubMainHub)') and Has(Hm, 'System.Classes, System.SysUtils, HubMain.Hub;')
    and Has(Hm, 'HubMainHub:= Self;') and Has(Hm, 'HubMainHub:= nil;'), Hm);
  FRec.Add('h2.7 backups written', TFile.Exists(TPath.Combine(P.Root, 'HubMain.pas.BCK1')) and TFile.Exists(TPath.Combine(P.Root, 'HubSpokeA.pas.BCK1')));
  var Left: string:= Cycles(P);
  FRec.Add('h3 no cycle after a re-index', C4Rx(Left, 'No circular unit dependencies found\.'), Left);

  var E: THsProj:= Proj('hubsurface', 'HubSurface', procedure(pRoot: string)
    begin
      TT170ai.EditText(TPath.Combine(pRoot, SPOKE_C), LOG_ADD, '  if Assigned(HubMainForm) then' + LF + LOG_ADD);
    end);
  O:= Plan(E, []).Out;
  FRec.Add(ID_A1, Has(O, '- bare uses (phase P4): 1 `Assigned(HubMainForm)` -> `Assigned(HubMainHub)`; 0 passed as a value') and C4Rx(O, 'spokes: 3 rewritten .*, 0 refused')
    and Has(O, '- prediction: the group breaks') and not C4Rx(O, 'AsForm:'), O);
  E:= Proj('hubsurface', 'HubSurface', WithC);
  O:= Plan(E, []).Out;
  FRec.Add('n1 with HubMainForm do refuses that spoke (with-member), 2 others rewritten, the group stays', Has(O, '- refused `HubSpokeC.pas`: with-member')
    and C4Rx(O, 'spokes: 2 rewritten') and Has(O, 'the group stays -- 1 spoke->hub edges remain'), O);
  E:= Proj('hubsurface', 'HubSurface', procedure(pRoot: string)
    begin
      TT170ai.EditText(TPath.Combine(pRoot, SPOKE_C), LOG_ADD, '  hubMainForm.log.Add(''x'');' + LF + '  FreeAndNil(HubMainForm);' + LF + LOG_ADD);
    end);
  O:= Plan(E, []).Out;
  FRec.Add('n1b FreeAndNil(HubMainForm): member-write, passed by reference',
    Has(O, '- refused `HubSpokeC.pas`: member-write -- line 16: `HubMainForm` is passed to FreeAndNil by reference'), O);
  E:= Proj('hubsurface', 'HubSurface', Bare);
  O:= Plan(E, []).Out;
  FRec.Add(ID_A21, Has(O, '- bare uses (phase P4): 1 `Assigned(HubMainForm)` -> `Assigned(HubMainHub)`; 2 passed as a value through `HubMainHubAsForm: TComponent`')  // dl:ok boolean-expression-complexity@0fec -- REVIEWED 2026-12-18 TESTCONVAI: the twin replays the runner script check for check in the runner order, so splitting it or sharing helpers would separate a check from the runner step it mirrors
    and Has(O, 'property AsForm: TComponent read HubGetAsForm;') and Has(O, 'function HubMainHubAsForm: TComponent;')
    and Has(O, '  if HubMainHub = nil then Result:= nil else Result:= HubMainHub.AsForm;') and C4Rx(O, 'spokes: 3 rewritten .*, 0 refused')
    and Has(O, '- prediction: the group breaks'), O);
  B:= Proj('hubsurface', 'HubSurface', Bare);
  var Bb0: Boolean:= Built(B, Errs);
  var BaseErr: string:= Errs;
  Out0:= Prog(B);
  P:= Proj('hubsurface', 'HubSurface', Bare);
  A:= Plan(P, ['--apply']);
  var Bb1: Boolean:= Built(P, Errs);
  Out1:= Prog(P);
  FRec.Add('a2.2 --apply with the bare uses: both copies build, stdout byte-identical (owner THubMain)', (A.Exit = 0) and Bb0 and Bb1 and C4Rx(Out0, 'owner THubMain')
    and (Out1 = Out0), 'exit=' + A.Exit.ToString + ' base=[' + BaseErr + '] applied=[' + Errs + '] before=[' + Out0 + '] after=[' + Out1 + ']');
  Sc:= Src(P, SPOKE_C);
  Hm:= Src(P, 'HubMain.pas');
  FRec.Add('a2.3 spoke C: Assigned(HubMainHub), HubMainHubAsForm twice, uses HubMain.Hub only; HubMain implements HubGetAsForm',
    Has(Sc, 'if Assigned(HubMainHub) and (HubMainHubAsForm <> nil) then ShowOwner(HubMainHubAsForm);') and not C4Rx(Sc, '(?m)^\s+HubMain;')
    and Has(Hm, 'function THubMain.HubGetAsForm: TComponent;'), Sc + LF + Hm);
  Left:= Cycles(P);
  FRec.Add('a2.4 no cycle after a re-index', C4Rx(Left, 'No circular unit dependencies found\.'), Left);
  E:= Proj('hubsurface', 'HubSurface', procedure(pRoot: string)
    begin
      TT170ai.EditText(TPath.Combine(pRoot, SPOKE_B), READY_IF, '  HubMainForm.Log:= HubMainForm.Log;' + LF + READY_IF);
    end);
  O:= Plan(E, []).Out;
  FRec.Add('n2 a write to a designer field: member-write', C4Rx(O, '- refused `HubSpokeB\.pas`: member-write -- line \d+: `HubMainForm\.Log :=` writes a component field'), O);
  E:= Proj('hubsurface', 'HubSurface', procedure(pRoot: string)
    begin
      TT170ai.EditText(TPath.Combine(pRoot, SPOKE_A), COUNTER_INC, '  Inc(HubMainForm.Mark);' + LF + COUNTER_INC);
    end);
  O:= Plan(E, []).Out;
  FRec.Add('n3 Inc(HubMainForm.Mark) on a Char: member-write, var parameter', Has(O, '- refused `HubSpokeA.pas`: member-write') and Has(O, 'is a var parameter'), O);

  E:= Proj('hubsurface', 'HubSurface', Stamp);
  O:= Plan(E, []).Out;
  FRec.Add(ID_P1, Has(O, '- hub routines (R1, phase P3): 1 of 1 inverted through pointers in `HubMain.Hub`: `HubStamp` -> `HubStampPtr` (1 spokes)')
    and Has(O, '- uses: 3 spokes drop `HubMain` (edge cut); 0 keep it') and Has(O, '- prediction: the group breaks')
    and Has(O, 'THubStampPtr = procedure(const pTag: string);') and Has(O, 'HubStampPtr: THubStampPtr;'), O);
  B:= Proj('hubsurface', 'HubSurface', Stamp);
  Bb0:= Built(B, Errs);
  BaseErr:= Errs;
  Out0:= Prog(B);
  P:= Proj('hubsurface', 'HubSurface', Stamp);
  A:= Plan(P, ['--apply']);
  Bb1:= Built(P, Errs);
  Out1:= Prog(P);
  FRec.Add('p2.1 --apply with the routine: exit 0, untouched + applied copies build', (A.Exit = 0) and Bb0 and Bb1,
    'exit=' + A.Exit.ToString + ' base=[' + BaseErr + '] applied=[' + Errs + '] ' + A.Out);
  FRec.Add('p2.2 stdout byte-identical, the stamp still printed through the pointer', (Out0 <> AI_NO_EXE) and (Out1 = Out0) and C4Rx(Out0, 'stamp c'),
    'before=[' + Out0 + '] after=[' + Out1 + ']');
  Sc:= Src(P, SPOKE_C);
  Hm:= Src(P, 'HubMain.pas');
  FRec.Add('p2.3 spoke C calls the pointer and uses HubMain.Hub only; HubMain assigns it in initialization', Has(Sc, 'HubStampPtr(''c'');')
    and not C4Rx(Sc, '(?m)^\s+HubMain;') and TRegEx.IsMatch(Hm, '(?s)'#10'initialization'#13#10'  HubStampPtr := HubStamp;', [roIgnoreCase]), Sc + LF + Hm);
  Left:= Cycles(P);
  FRec.Add('p2.4 no cycle after a re-index', C4Rx(Left, 'No circular unit dependencies found\.'), Left);
  E:= Proj('hubsurface', 'HubSurface', procedure(pRoot: string)
    begin
      TT170ai.EditText(TPath.Combine(pRoot, SPOKE_C), 'end;' + LF + LF + 'end.', 'end;' + LF + LF + 'initialization' + LF + '  HubStamp(''init'');' + LF + LF + 'end.');
    end);
  O:= Plan(E, []).Out;
  FRec.Add('p3 control: a call from the spoke''s initialization keeps the edge (init-order), the group stays', Has(O, '- `HubSpokeC.pas` keeps `HubStamp`: init-order')
    and Has(O, '- uses: 2 spokes drop `HubMain` (edge cut); 1 keep it for other hub symbols: `HubStamp` 1')
    and Has(O, 'the group stays -- 1 spoke->hub edges remain'), O);
  E:= Proj('hubsurface', 'HubSurface', procedure(pRoot: string)
    begin
      TT170ai.EditText(TPath.Combine(pRoot, 'HubMain.pas'), 'procedure Run;' + LF + LF + 'implementation', 'procedure Run;' + LF + 'function HubSelf: THubMain;' + LF + LF + 'implementation');
      TT170ai.EditText(TPath.Combine(pRoot, 'HubMain.pas'), 'procedure Run;' + LF + 'begin', 'function HubSelf: THubMain;' + LF + 'begin' + LF + '  Result:= HubMainForm;' + LF + 'end;'
        + LF + LF + 'procedure Run;' + LF + 'begin');
      TT170ai.EditText(TPath.Combine(pRoot, SPOKE_C), LOG_ADD, '  if HubSelf <> nil then' + LF + LOG_ADD);
    end);
  O:= Plan(E, []).Out;
  FRec.Add('p4 control: a routine whose signature names a class of the cycle is refused signature-in-cycle and keeps its spoke''s edge',
    Has(O, '- refused routine `HubSelf`: signature-in-cycle') and Has(O, '1 keep it for other hub symbols: `HubSelf` 1') and Has(O, 'the group stays'), O);
  E:= Proj('hubsurface', 'HubSurface', procedure(pRoot: string)
    begin
      TT170ai.EditText(TPath.Combine(pRoot, SPOKE_A), COUNTER_INC, '  HubMainForm.Counter:= HubMainForm.Tag + 1;');
    end);
  O:= Plan(E, []).Out;
  FRec.Add('n5 an ancestor member (Tag): refused member-unsupported, only spoke A refused', Has(O, '- refused member `Tag`: member-unsupported')
    and Has(O, '- refused `HubSpokeA.pas`: member-unsupported') and C4Rx(O, 'spokes: 2 rewritten'), O);
  if TFile.Exists(TT170ai.LibraryDb) then
  begin
    E:= Proj('hubsurface', 'HubSurface', Anc);
    O:= Plan(E, [], TT170ai.LibraryDb).Out;
    FRec.Add(ID_P5, Has(O, '- surface: 6 of 6 members -- 1 read-only (designer fields), 2 read/write (plain fields), 3 methods')
      and Has(O, 'property Tag: NativeInt read HubGetTag write HubSetTag;') and Has(O, 'function HasParent: Boolean;') and C4Rx(O, 'spokes: 3 rewritten .*, 0 refused')
      and Has(O, '- prediction: the group breaks'), O);
    B:= Proj('hubsurface', 'HubSurface', Anc);
    Bb0:= Built(B, Errs);
    BaseErr:= Errs;
    Out0:= Prog(B);
    P:= Proj('hubsurface', 'HubSurface', Anc);
    A:= Plan(P, ['--apply'], TT170ai.LibraryDb);
    Bb1:= Built(P, Errs);
    Out1:= Prog(P);
    FRec.Add('p6 --apply with the ancestor members: both copies build, stdout byte-identical', (A.Exit = 0) and Bb0 and Bb1 and (Out0 <> AI_NO_EXE) and (Out1 = Out0),
      'exit=' + A.Exit.ToString + ' base=[' + BaseErr + '] applied=[' + Errs + '] before=[' + Out0 + '] after=[' + Out1 + ']');
  end
  else
  begin
    FRec.Add(ID_P5, True, 'SKIP: no platform library DB');
    FRec.Add('p6 --apply with the ancestor members: both copies build, stdout byte-identical', True, 'SKIP: no platform library DB');
  end;
  var K: THsProj:= Proj('guardeduses', 'GuardedUses');
  var K0: string:= SrcHash(K.Root);
  R:= Plan(K, ['--apply']);
  FRec.Add('n6 a two-unit knot: not-hub-shaped (2 hubs), exit 1, nothing written', (R.Exit = 1) and Has(R.Out, 'refused: not-hub-shaped -- 2 hubs') and (SrcHash(K.Root) = K0),
    'exit=' + R.Exit.ToString + ' ' + R.Out);

  O:= Plan(P0, []).Out;
  FRec.Add(ID_Q1, Has(O, '# Cycle refactoring playbook') and Has(O, '## Group 1 (4 units): hub-shaped -- recipe R3 in place of Part A / Part B (--hub-surface)')  // dl:ok boolean-expression-complexity@c573 -- REVIEWED 2026-12-18 TESTCONVAI: the twin replays the runner script check for check in the runner order, so splitting it or sharing helpers would separate a check from the runner step it mirrors
    and C4Rx(O, 'hub hubmain: in 3 edges') and Has(O, '## Group 1 (4 units): hub-surface recipe R3') and not C4Rx(O, '## Cycle 1:') and not C4Rx(O, 'Untangle'), O);
  O:= Plan(K, []).Out;
  FRec.Add('q2 control: a knot R3 refuses gets the note and the planner''s own plan', Has(O, '- group 1: hub-surface recipe R3 refused: not-hub-shaped')
    and C4Rx(O, '## Cycle 1:'), O);
  var JsCode: Integer;
  var Js: string:= Raw(['cycles', '--causes', '--format', 'json', '--hub-surface', '--db', P0.Db, '--library-db', 'none'], JsCode, True);
  var Jd: string:= Raw(['cycles', '--causes', '--format', 'json', C_NO_HUB, '--db', P0.Db, '--library-db', 'none'], X, True);
  var BadCode: Integer;
  Raw(['cycles', '--format', 'json', '--hub-surface', '--db', P0.Db, '--library-db', 'none'], BadCode, False);
  var Jx: TJSONValue;
  var Fx: TJSONValue:= ParseFix(Js, Jx);
  try
    FRec.Add(ID_Q3, (JsCode = 0) and (Fx <> nil) and (C4Str(Fx, 'part') = 'r3') and (C4Str(Fx, 'recipe') = 'hub-surface')  // dl:ok boolean-expression-complexity@eb36 -- REVIEWED 2026-12-18 TESTCONVAI: the twin replays the runner script check for check in the runner order, so splitting it or sharing helpers would separate a check from the runner step it mirrors
      and (C4Str(Fx, 'available') = 'true') and (C4Len(Fx, 'edges') = 3) and C4Rx(C4Str(Fx, 'apply'), '--hub-surface .*--cycle 1 --apply$'),  // dl:ok magic-literal@847c -- REVIEWED 2026-12-18 TESTCONVAI: the twin replays the runner script check for check in the runner order, so splitting it or sharing helpers would separate a check from the runner step it mirrors
      'exit=' + JsCode.ToString + ' ' + Js);
  finally
    Jx.Free;
  end;
  var Jy: TJSONValue;
  var Fd: TJSONValue:= ParseFix(Jd, Jy);
  try
    FRec.Add('q4 control: without --hub-surface the fix object is the planner''s (default unchanged)',
      (Fd <> nil) and (C4Str(Fd, 'part') <> 'r3') and C4Rx(C4Str(Fd, 'dry_run'), '--fix'), Jd);
  finally
    Jy.Free;
  end;
  FRec.Add('q5 --format json --hub-surface without --causes: exit 2', BadCode = 2, 'exit=' + BadCode.ToString);

  var W: THsProj:= Proj('hubsurface', 'HubSurface', WithC);
  var P0h: string:= SrcHash(P0.Root);
  var Kd: string:= Raw(['cycles', '--plan', '--db', K.Db, '--library-db', 'none'], X, False);
  var Ko: string:= Raw(['cycles', '--plan', C_NO_HUB, '--db', K.Db, '--library-db', 'none'], X, False);
  var Wd: string:= Raw(['cycles', '--plan', '--db', W.Db, '--library-db', 'none'], X, False);
  var Wo: string:= Raw(['cycles', '--plan', C_NO_HUB, '--db', W.Db, '--library-db', 'none'], X, False);
  var BothCode: Integer;
  Raw(['cycles', '--plan', '--hub-surface', C_NO_HUB, '--db', P0.Db, '--library-db', 'none'], BothCode, False);
  var Ap: string:= Raw(['cycles', '--plan', '--apply', '--cycle', '1', C_NO_HUB, '--db', P0.Db, '--library-db', 'none'], X, False);
  FRec.Add(ID_D1, C4Rx(Ko, 'cycles --fix --no-hub-surface') and SameText(Kd, Ko.Replace(' ' + C_NO_HUB, '')) and not C4Rx(Kd, 'recipe R3') and C4Rx(Kd, '## Cycle 1:'), Kd);
  var Wh: string:= Plan(W, []).Out;
  FRec.Add(ID_D2, Has(Wh, 'the group stays -- 1 spoke->hub edges remain') and C4Rx(Wo, 'cycles --fix --no-hub-surface') and SameText(Wd, Wo.Replace(' ' + C_NO_HUB, ''))
    and not C4Rx(Wd, 'recipe R3'), Wd);
  FRec.Add('d3 --hub-surface with --no-hub-surface: exit 2', BothCode = 2, 'exit=' + BothCode.ToString);
  FRec.Add('d4 --plan --apply without --hub-surface writes nothing', (SrcHash(P0.Root) = P0h) and not TFile.Exists(TPath.Combine(P0.Root, 'HubMain.Hub.pas')), Ap);
end;

procedure TDLT170aiCyclefixHubsurfaceDccTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: RAD Studio not installed';
    Exit;
  end;
  var Fx: TT4e6Fx:= TT4e6Fx.Create('t170aihubsurface');
  try
    try
      var S: THubSurface:= THubSurface.Create(Fx, FRec);
      try
        S.Run;
      finally
        S.Free;
      end;
    except
      on E: Exception do
        TT4e6.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT170aiCyclefixHubsurfaceDccTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170aiCyclefixHubsurfaceDccTest.T170aiCyclefixHubsurfaceDccCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T170aiCyclefixHubsurfaceDccCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT170aiCyclefixHubsurfaceDccTest);

end.
