unit DLT.T4e7.CyclefixR2MulticlassDcc;

/// <summary>Twin of run_cyclefix_r2_multiclass_dcc.ps1 (1.42 cyc2): a member hand-over (R2) edge through MORE THAN ONE class is
/// cut with one interface per class, all-or-nothing. ACCEPT_TAB (planned, followed, built, run, stdout compared): two, three,
/// nested, comma, lines, libwrite, redecl, castlib; the second-interface suffix next to an existing leaf (l1-l4); `cycles --fix
/// --apply` writes the follower's bytes (f1-f4); the cast seam repaired by E2015 through the ancestor (g1-g3); the single-class
/// plan equals the frozen golden (h0-h2); REFUSE_TAB shapes planned only (z1-z9, five checks each: not cut, the refusal kind, the
/// names, no partial plan, the follower writes nothing); the no-class operand (c1, c2); a name private to its library unit (v1,
/// v2); two positive controls (pc1-pc4); s0 / z9 the library copy and the library DBs unchanged.</summary>
/// <remarks>One test per Check line of the runner (labels identical). The engine reads the per-process scratch COPY of the
/// platform library (TS11Lib.Path); `--fix` calls hold a dcc slot of the machine-wide gate; msbuild goes through TT4e7.GatedBat; the
/// follower is the repo's own script in a spawned pwsh (PWSH-ALLOW row of the R1 twin). Program output is compared as decoded
/// text (the runner compares base64 of the bytes). The golden plan is read from tests\fixtures\cyclefix\multiclass. Without RAD
/// Studio / the library every test passes as SKIP, as the runner exits SKIP. The runner's -FreezeGolden switch (a maintenance mode
/// that rewrites the golden) is not a check and is not twinned. Category t4e7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_r2_multiclass_dcc.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e7')]
  TDLT4e7CyclefixR2MulticlassDccTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e7CyclefixR2MulticlassDccCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e7.Common,
  DLT.T4e7.CycDcc,
  DLT.T4fs11.Common;

type
  /// <summary>One fixture variant: its tag, the interfaces its plan must declare and the pattern of the classes the followed consumer must not name.</summary>
  TAccept = record
    Tag: string;
    Ifaces: string;
    NoClassRx: string;
  end;

  /// <summary>One refused shape.</summary>
  TRefuse = record
    Tag, Kind, Names: string;
  end;

  /// <summary>What Test-Accepted returns.</summary>
  TAccepted = record
    Out0: string;
    Edit: string;
    Dproj: string;
  end;

  /// <summary>A patch of one fixture copy.</summary>
  TPrep = procedure(const pDir: string);

const
  MW = 'tests\fixtures\cyclefix\memberwrite';
  GOLDEN_REL = 'tests\fixtures\cyclefix\multiclass\single-class-plan.golden';
  PROJ = 'MemberWrite.dproj';
  UI = 'DemoUIConnect.pas';
  GP = 'DemoGagePort.pas';
  HANDOVER = 'by **member hand-over through an extracted interface**';
  ATTACH_OLD = 'procedure TDemoUIConnect.Attach;~begin~  if not (Owner is TDemoGagePort) then~    Exit;~  with Owner as TDemoGagePort do~' +
    '    Log.Add(Format(''ui connected (last gage %d)'', [LastGage]));~end;';
  PORT_DECL = '  /// <summary>Stand-in for the gage-port form: a channel feeding a log.</summary>';
  PORT_CTOR = '  FLog := TStringList.Create;~';
  HEAD_UI = 'procedure TDemoUIConnect.Attach;~var~  I: Integer;~  Part: TComponent;~begin~  if not (Owner is TDemoGagePort) then~    Exit;~' +
    '  with Owner as TDemoGagePort do~    Log.Add(Format(''ui connected (last gage %d)'', [LastGage]));~';
  C_S0 = 's0 the platform library was copied into the scratch dir';
  C_Z9 = 'z9 the library DB given is unchanged (size + mtime)';
  ACCEPT_TAB: array[0..7] of TAccept = (
    (Tag: 'two'; Ifaces: 'IDemoGageAuxSurface|IDemoGagePortSurface'; NoClassRx: '\bTDemoGage(Aux|Port)\b'),
    (Tag: 'three'; Ifaces: 'IDemoGageAuxSurface|IDemoGageChildSurface|IDemoGagePortSurface';
     NoClassRx: '\bTDemoGage(Aux|Child|Port)\b'),
    (Tag: 'nested'; Ifaces: 'IDemoGageAuxSurface|IDemoGagePortSurface'; NoClassRx: '\bTDemoGage(Aux|Port)\b'),
    (Tag: 'comma'; Ifaces: 'IDemoGageAuxSurface|IDemoGagePortSurface'; NoClassRx: '\bTDemoGage(Aux|Port)\b'),
    (Tag: 'lines'; Ifaces: 'IDemoGageAuxSurface|IDemoGagePortSurface'; NoClassRx: '\bTDemoGage(Aux|Port)\b'),
    (Tag: 'libwrite'; Ifaces: 'IDemoGagePortSurface'; NoClassRx: '\bTDemoGagePort\b'),
    (Tag: 'redecl'; Ifaces: 'IDemoGageLabSurface|IDemoGagePortSurface'; NoClassRx: '\bTDemoGage(Lab|Port)\b'),
    (Tag: 'castlib'; Ifaces: 'IDemoGagePortSurface'; NoClassRx: '\bTDemoGagePort\b'));
  REFUSE_TAB: array[0..8] of TRefuse = (
    (Tag: 'z1'; Kind: 'ref-counted'; Names: 'TDemoGageZed'), (Tag: 'z2'; Kind: 'no-iinterface'; Names: 'TDemoGageZed'),
    (Tag: 'z3'; Kind: 'receiver-unknown'; Names: 'TDemoGageZed'), (Tag: 'z4'; Kind: 'with-member'; Names: 'Free'),
    (Tag: 'z5'; Kind: 'with-member'; Names: 'TDemoGageZed.*Free'), (Tag: 'z6'; Kind: 'with-member'; Names: 'TDemoGageZed.*Free'),
    (Tag: 'z7'; Kind: 'with-member'; Names: 'protected'), (Tag: 'z8'; Kind: 'with-member'; Names: 'indexed'),
    (Tag: 'z9'; Kind: 'class-method'; Names: 'Free'));
  FOLLOW_EXIT = 2;
  FIX_FILES: array[0..2] of string = ('DemoUIConnect.pas', 'DemoGagePort.pas', 'DemoGagePort.Untangle.pas');

function Ids: TArray<string>;
begin
  Result:= [C_S0];
  for var A: TAccept in ACCEPT_TAB do
  begin
    Result:= Result + [A.Tag + '-a0 the untouched copy builds', A.Tag + '-a1 planned (exit 0), cut by member hand-over'];
    for var I: string in A.Ifaces.Split(['|']) do
      Result:= Result + [A.Tag + '-a2 the plan declares ' + I];
    Result:= Result + [A.Tag + '-a3 a re-plan from the same DB is byte-identical',
      A.Tag + '-a4 a plan from a fresh index is byte-identical (DB name aside)', A.Tag + '-a5 the follower applies cycle 1 (exit 0)',
      A.Tag + '-a6 the followed consumer code names no class of the edge',
      A.Tag + '-a7 the followed copy builds (BUILD_EXITCODE=0, no error E / fatal F)',
      A.Tag + '-a8 its stdout is byte-identical to the untouched build''s'];
  end;
  Result:= Result + ['n1 Owner is carried under the free getter name: TPersistent declares GetOwner',
    'n2 the nested stdout really holds the inner class''s name (the outer one''s is auxname)', 'pc3 it still compiles',
    'pc4 its stdout DIFFERS from the untouched build (the libwrite compare has teeth)', 'pc1 it still compiles',
    'pc2 its stdout DIFFERS from the untouched build (the compare has teeth)',
    'l1 planned; IDemoGagePortSurface2 and IDemoGageAuxSurface', 'l2 the follower applies it', 'l3 it builds', 'l4 its stdout is byte-identical',
    'f1 --fix --apply exits 0', 'f2 compile ok and verified'];
  for var F: string in FIX_FILES do
    Result:= Result + ['f3 ' + F + ' equals the follower''s bytes'];
  Result:= Result + ['f4 the fixed copy runs byte-identically', 'g1 the seam is active and the run exits 0', 'g2 one E2015 repair, compile ok',
    'g3 the repaired line casts through the ancestor to the second interface', 'h0 the golden exists',
    'h1 the single-class plan is byte-identical to the f70071d8 golden', 'h2 the golden really is a member hand-over plan'];
  for var Z: TRefuse in REFUSE_TAB do
    Result:= Result + [Z.Tag + '1 not cut by member hand-over', Z.Tag + '2 the plan refuses ' + Z.Kind,
      Z.Tag + '3 the refusal names ' + Z.Names, Z.Tag + '4 no partial plan: no interface of the edge in it',
      Z.Tag + '5 the follower writes nothing (exit ' + FOLLOW_EXIT.ToString + ')'];
  Result:= Result + ['c1 the edge refuses other-ref, naming the interface and its line', 'c2 the old wording is gone',
    'v1 planned by member hand-over (TComponent.FOwner does not refuse it)', 'v2 FOwner is not on the interface', C_Z9];
end;

procedure EditFiles(const pDir: string);
begin
  TCycDcc.CopyTree(TDLPaths.Repo(MW), pDir);
end;

function Sha(const pPath: string): string;
begin
  Result:= TT4e7.Sha1(pPath);
end;

/// <summary>Get-TreeHash: name=hash of every .pas / .dpr / .dproj, sorted.</summary>
function TreeHash(const pDir: string): string;
begin
  var Names: TStringList:= TStringList.Create;
  try
    for var F: string in TDirectory.GetFiles(pDir) do
      if SameText(TPath.GetExtension(F), '.pas') or SameText(TPath.GetExtension(F), '.dpr') or SameText(TPath.GetExtension(F), '.dproj') then
        Names.Add(TPath.GetFileName(F));
    Names.Sort;
    Result:= '';
    for var N: string in Names do
      Result:= Result + N + '=' + Sha(TPath.Combine(pDir, N)) + ';';
  finally
    Names.Free;
  end;
end;

procedure AddAuxClass(const pGp, pExtra, pCreate: string);
begin
  TCycDcc.EditFile(pGp, PORT_DECL, '  /// <summary>A part of a port, with a note.</summary>~  TDemoGageAux = class(TComponent)~  private~' +
    '    FNote: string;~  public~    /// <summary>The note.</summary>~    property Note: string read FNote write FNote;~  end;~~' +
    pExtra + PORT_DECL);
  TCycDcc.EditFile(pGp, PORT_CTOR, PORT_CTOR + pCreate);
end;

procedure PrepTwo(const pDir: string);
begin
  AddAuxClass(TPath.Combine(pDir, GP), '', '  TDemoGageAux.Create(Self).Note := ''first note'';~');
  TCycDcc.EditFile(TPath.Combine(pDir, UI), ATTACH_OLD, HEAD_UI +
    '  for I := 0 to Owner.ComponentCount - 1 do~  begin~    Part := Owner.Components[I];~    if Part is TDemoGageAux then~    begin~' +
    '      (Owner as TDemoGagePort).Log.Add(''aux '' + (Part as TDemoGageAux).Note);~      (Part as TDemoGageAux).Note := ''seen'';~' +
    '      (Owner as TDemoGagePort).Log.Add(''aux now '' + (Part as TDemoGageAux).Note);~    end;~  end;~end;');
end;

procedure PrepThree(const pDir: string);
begin
  AddAuxClass(TPath.Combine(pDir, GP), '  /// <summary>A part with a level.</summary>~  TDemoGageChild = class(TDemoGageAux)~  private~' +
    '    FLevel: Integer;~  public~    /// <summary>The level.</summary>~    property Level: Integer read FLevel write FLevel;~  end;~~',
    '  TDemoGageAux.Create(Self).Note := ''plain aux'';~  with TDemoGageChild.Create(Self) do~  begin~    Note := ''child note'';~' +
    '    Level := 7;~  end;~');
  TCycDcc.EditFile(TPath.Combine(pDir, UI), ATTACH_OLD, 'procedure TDemoUIConnect.Attach;~var~  I: Integer;~  Part: TComponent;~' +
    '  Kid: TDemoGageChild; // retyped to the interface~begin~  if not (Owner is TDemoGagePort) then~    Exit;~' +
    '  with Owner as TDemoGagePort do~    Log.Add(Format(''ui connected (last gage %d)'', [LastGage]));~' +
    '  for I := 0 to Owner.ComponentCount - 1 do~  begin~    Part := Owner.Components[I];~    if Part is TDemoGageAux then~' +
    '      (Owner as TDemoGagePort).Log.Add(''aux or child '' + (Part as TDemoGageAux).Note);~    if Part is TDemoGageChild then~    begin~' +
    '      Kid := Part as TDemoGageChild;~      (Owner as TDemoGagePort).Log.Add(Format(''child %s level %d'', [Kid.Note, Kid.Level]));~' +
    '    end;~  end;~end;');
end;

/// <summary>Set-OverlapPair: Aux and Port named; pHead is the `with` head over both classes.</summary>
procedure SetOverlapPair(const pDir, pHead: string);
begin
  AddAuxClass(TPath.Combine(pDir, GP), '', '  Name := ''portname'';~  with TDemoGageAux.Create(Self) do~  begin~' +
    '    Name := ''auxname'';~    Note := ''first note'';~  end;~');
  TCycDcc.EditFile(TPath.Combine(pDir, UI), ATTACH_OLD, HEAD_UI + '  for I := 0 to Owner.ComponentCount - 1 do~  begin~' +
    '    Part := Owner.Components[I];~    if Part is TDemoGageAux then~' + pHead + '~        Log.Add(''note '' + Note + '' name '' + Name);~  end;~end;');
end;

procedure PrepNested(const pDir: string);
begin
  SetOverlapPair(pDir, '      with Part as TDemoGageAux do~        with Owner as TDemoGagePort do');
end;

procedure PrepComma(const pDir: string);
begin
  SetOverlapPair(pDir, '      with Part as TDemoGageAux, Owner as TDemoGagePort do');
end;

procedure PrepLines(const pDir: string);
begin
  SetOverlapPair(pDir, '      with Part as TDemoGageAux,~        Owner as TDemoGagePort do');
end;

procedure PrepLibWrite(const pDir: string);
begin
  TCycDcc.EditFile(TPath.Combine(pDir, GP), PORT_CTOR, PORT_CTOR + '  Name := ''portname'';~');
  TCycDcc.EditFile(TPath.Combine(pDir, UI), ATTACH_OLD, 'procedure TDemoUIConnect.Attach;~begin~  Name := ''uiname'';~  Tag := 3;~' +
    '  if not (Owner is TDemoGagePort) then~    Exit;~  with Owner as TDemoGagePort do~  begin~    Tag := 7;~' +
    '    Log.Add(Format(''tag %d name %s'', [Tag, Name]));~  end;~' +
    '  (Owner as TDemoGagePort).Log.Add(Format(''own tag %d name %s'', [Self.Tag, Self.Name]));~end;');
end;

procedure PrepRedecl(const pDir: string);
begin
  var G: string:= TPath.Combine(pDir, GP);
  TCycDcc.EditFile(G, '  System.Classes;', '  System.Classes,~  Vcl.Controls,~  Vcl.StdCtrls;');
  TCycDcc.EditFile(G, PORT_DECL, '  /// <summary>A label of a port.</summary>~  TDemoGageLab = class(TLabel)~  end;~~' + PORT_DECL);
  TCycDcc.EditFile(G, PORT_CTOR, PORT_CTOR + '  TDemoGageLab.Create(Self).Caption := ''first caption'';~');
  TCycDcc.EditFile(TPath.Combine(pDir, UI), ATTACH_OLD, HEAD_UI + '  for I := 0 to Owner.ComponentCount - 1 do~  begin~' +
    '    Part := Owner.Components[I];~    if Part is TDemoGageLab then~      with Part as TDemoGageLab do~      begin~' +
    '        (Owner as TDemoGagePort).Log.Add(''caption '' + Caption);~        Caption := ''second caption'';~' +
    '        (Owner as TDemoGagePort).Log.Add(''caption '' + Caption);~      end;~  end;~end;');
end;

procedure PrepCastLib(const pDir: string);
begin
  TCycDcc.EditFile(TPath.Combine(pDir, GP), PORT_CTOR, PORT_CTOR + '  Name := ''portname'';~');
  TCycDcc.EditFile(TPath.Combine(pDir, UI), ATTACH_OLD, 'procedure TDemoUIConnect.Attach;~begin~  Name := ''uiname'';~' +
    '  if not (Owner is TDemoGagePort) then~    Exit;~  (Owner as TDemoGagePort).Tag := 9;~' +
    '  (Owner as TDemoGagePort).Log.Add(''name '' + (Owner as TDemoGagePort).Name);~' +
    '  (Owner as TDemoGagePort).Log.Add(IntToStr((Owner as TDemoGagePort).Tag));~end;');
end;

/// <summary>Set-SecondClass: Port + a second class TDemoGageZed declared with pHeritage, tested through pTest.</summary>
procedure SetSecondClass(const pDir, pHeritage, pTest: string);
begin
  TCycDcc.EditFile(TPath.Combine(pDir, GP), PORT_DECL, '  /// <summary>The second class.</summary>~  TDemoGageZed = class(' + pHeritage +
    ')~  private~    FTag: Integer;~  public~    /// <summary>The tag.</summary>~    property Tag2: Integer read FTag;~  end;~~' + PORT_DECL);
  TCycDcc.EditFile(TPath.Combine(pDir, UI), ATTACH_OLD, 'procedure TDemoUIConnect.Attach;~var~  Part: TComponent;~begin~' +
    '  if not (Owner is TDemoGagePort) then~    Exit;~  with Owner as TDemoGagePort do~' +
    '    Log.Add(Format(''ui connected (last gage %d)'', [LastGage]));~  Part := Owner;~' + pTest + '~end;');
end;

const
  Z_TESTS: array[0..8] of string = (
    '  if Part is TDemoGageZed then~    Exit;', '  if Part is TDemoGageZed then~    Exit;',
    '  if (Owner.Components[0] as TDemoGageZed).Tag2 = 0 then~    Exit;',
    '  if Part is TDemoGageZed then~    with Part as TDemoGageZed do~      with Part as TDemoGagePort do~        Free;',
    '  if Part is TDemoGageZed then~    with Part as TDemoGageZed do~      if Tag2 = 0 then~        Free;',
    '  if Part is TDemoGageZed then~    with~      Part as TDemoGageZed do~      if Tag2 = 0 then~        Free;',
    '  if Part is TDemoGageZed then~    with Part as TDemoGageZed do~      if Text = '''' then~        Exit;',
    '  if Part is TDemoGageZed then~    with Part as TDemoGageZed do~      if Components[0] = nil then~        Exit;',
    '  if Part is TDemoGageZed then~    (Part as TDemoGageZed).Free;');
  Z_HERITAGE: array[0..8] of string = ('TInterfacedObject', 'TObject', 'TComponent', 'TComponent', 'TComponent', 'TComponent',
    'TCustomLabel', 'TComponent', 'TComponent');
  Z_LABEL = 'z7';

procedure PrepRefusal(const pTag, pDir: string);
begin
  for var I: Integer:= 0 to High(REFUSE_TAB) do
    if REFUSE_TAB[I].Tag = pTag then
    begin
      if pTag = Z_LABEL then
        TCycDcc.EditFile(TPath.Combine(pDir, GP), '  System.Classes;', '  System.Classes,~  Vcl.StdCtrls;');
      SetSecondClass(pDir, Z_HERITAGE[I], Z_TESTS[I]);
    end;
end;

type
  /// <summary>The run state of one script run.</summary>
  TMulti = class
  strict private
    FRec: TC4Rec;
    FFx: TT4e7Fx;
    FLib: string;
    function PlanFile(const pDproj, pTag: string; out pDb: string): TCycPlan;
    function RePlan(const pDb, pTag: string): TCycPlan;
    function RunFix(const pDproj, pDb: string; const pExtra: array of string; const pBreak: string; out pErr: string): TDLProcResult;
    function Accepted(const pA: TAccept; pPrep: TPrep): TAccepted;
    function Follow(const pPlanFile, pRoot: string): Integer;
    function Normal(const pText, pDir: string): string;
    procedure RunAccepted(out pTwo, pNest, pLw: TAccepted);
    procedure RunControls(const pTwo, pNest, pLw: TAccepted);
    procedure RunFixApply(const pTwo: TAccepted);
    procedure RunBreak;
    procedure RunGolden;
    procedure RunRefusals;
    procedure RunOdds;
  public
    constructor Create(pRec: TC4Rec; pFx: TT4e7Fx; const pLib: string);
    procedure Run;
  end;

constructor TMulti.Create(pRec: TC4Rec; pFx: TT4e7Fx; const pLib: string);
begin
  inherited Create;
  FRec:= pRec;
  FFx:= pFx;
  FLib:= pLib;
end;

/// <summary>Get-PlanFile: index the project into <tag>.sqlite and plan it.</summary>
function TMulti.PlanFile(const pDproj, pTag: string; out pDb: string): TCycPlan;
begin
  pDb:= FFx.P(pTag + '.sqlite');
  TCycDcc.IndexProject(FFx.Work, pDproj, pDb, '');
  Result:= TCycDcc.PlanOf(FFx.Work, pDb, FLib, pTag, '');
end;

function TMulti.RePlan(const pDb, pTag: string): TCycPlan;
begin
  Result:= TCycDcc.PlanOf(FFx.Work, pDb, FLib, pTag, '');
end;

/// <summary>Invoke-Fix: `cycles --fix` as JSON with DRAGLINT_CYCLEFIX_BREAK set around the spawn; holds a dcc slot.</summary>
function TMulti.RunFix(const pDproj, pDb: string; const pExtra: array of string; const pBreak: string; out pErr: string): TDLProcResult;
begin
  var A: TArray<string>:= ['cycles', '--fix', '--project', pDproj, '--db', pDb, '--library-db', FLib, '--format', 'json'];
  for var X: string in pExtra do
    A:= A + [X];
  SetEnvironmentVariable('DRAGLINT_CYCLEFIX_BREAK', (if pBreak = '' then nil else PChar(pBreak)));
  var Held: IT4eSlot:= TT4eDcc.Slot(False); // dl:ok write-only-local@478f -- REVIEWED 2026-12-18 TESTCONVAJ: the reference IS the held gate slot; dropping it releases the slot
  try
    Result:= TDLProcess.Run(TDLPaths.EngineExe, A, FFx.Work);
  finally
    Held:= nil;
    SetEnvironmentVariable('DRAGLINT_CYCLEFIX_BREAK', nil);
  end;
  pErr:= Result.StdErr;
end;

function TMulti.Follow(const pPlanFile, pRoot: string): Integer;
begin
  Result:= TT4e7.Follow(pPlanFile, 1, pRoot, FFx.Work).ExitCode;
end;

/// <summary>Get-Normal: the plan text with the tree and DB paths out of it, so two trees compare.</summary>
function TMulti.Normal(const pText, pDir: string): string;
begin
  Result:= pText.Replace(pDir, '<ROOT>').Replace(pDir.Replace('\', '/'), '<ROOT>').Replace(FFx.Work, '<WORK>').Replace(#13#10, #10);
end;

/// <summary>Test-Accepted: untouched build + stdout, plan twice and from a fresh index, follow, build, run.</summary>
function TMulti.Accepted(const pA: TAccept; pPrep: TPrep): TAccepted;
begin
  var Base: string:= FFx.P(pA.Tag + '-base');
  var Edit: string:= FFx.P(pA.Tag + '-edit');
  EditFiles(Base);
  EditFiles(Edit);
  pPrep(Base);
  pPrep(Edit);
  var DpB: string:= TPath.Combine(Base, PROJ);
  var DpE: string:= TPath.Combine(Edit, PROJ);
  var T: string:= pA.Tag;
  var B0: TCycBuild:= TCycDcc.Build(FFx.Work, DpB);
  FRec.Add(T + '-a0 the untouched copy builds', B0.Ok, B0.Errors);
  var Out0: string:= TCycDcc.RunProgram(DpB);
  var Db: string;
  var Plan: TCycPlan:= PlanFile(DpE, T, Db);
  FRec.Add(T + '-a1 planned (exit 0), cut by member hand-over', (Plan.Exit = 0) and Plan.Text.Contains(HANDOVER), 'exit=' + Plan.Exit.ToString);
  for var I: string in pA.Ifaces.Split(['|']) do
    FRec.Add(T + '-a2 the plan declares ' + I, PsMatch(Plan.Text, '(?m)^\s*' + I + ' = interface'));
  var Again: TCycPlan:= RePlan(Db, T + '-again');
  FRec.Add(T + '-a3 a re-plan from the same DB is byte-identical', Again.Text = Plan.Text);
  var Db2: string:= FFx.P(T + '-fresh.sqlite');
  TCycDcc.IndexProject(FFx.Work, DpE, Db2, '');
  var Fresh: TCycPlan:= TCycDcc.PlanOf(FFx.Work, Db2, FLib, T + '-fresh', '');
  FRec.Add(T + '-a4 a plan from a fresh index is byte-identical (DB name aside)', Fresh.Text.Replace(T + '-fresh', T) = Plan.Text);
  var Fo: Integer:= Follow(Plan.FilePath, Edit);
  FRec.Add(T + '-a5 the follower applies cycle 1 (exit 0)', Fo = 0);
  var Ut: string:= TCycDcc.NoComments(TCycDcc.ReadText(TPath.Combine(Edit, UI)));
  FRec.Add(T + '-a6 the followed consumer code names no class of the edge', not PsMatch(Ut, pA.NoClassRx));
  var B1: TCycBuild:= TCycDcc.Build(FFx.Work, DpE);
  FRec.Add(T + '-a7 the followed copy builds (BUILD_EXITCODE=0, no error E / fatal F)', B1.Ok, B1.Errors);
  var Out1: string:= TCycDcc.RunProgram(DpE);
  FRec.Add(T + '-a8 its stdout is byte-identical to the untouched build''s', (Out0 <> TCycDcc.NO_EXE) and (Out1 = Out0));
  Result.Out0:= Out0;
  Result.Edit:= Edit;
  Result.Dproj:= DpE;
end;

procedure TMulti.RunAccepted(out pTwo, pNest, pLw: TAccepted);
begin
  pTwo:= Accepted(ACCEPT_TAB[0], PrepTwo);
  Accepted(ACCEPT_TAB[1], PrepThree);
  pNest:= Accepted(ACCEPT_TAB[2], PrepNested);
  Accepted(ACCEPT_TAB[3], PrepComma);
  Accepted(ACCEPT_TAB[4], PrepLines);
  pLw:= Accepted(ACCEPT_TAB[5], PrepLibWrite);
  Accepted(ACCEPT_TAB[6], PrepRedecl);
  Accepted(ACCEPT_TAB[7], PrepCastLib);
end;

procedure TMulti.RunControls(const pTwo, pNest, pLw: TAccepted);
begin
  var Np: string:= TCycDcc.ReadText(TPath.Combine(pNest.Edit, GP));
  FRec.Add('n1 Owner is carried under the free getter name: TPersistent declares GetOwner',
    PsMatch(Np, 'function TDemoGageAux\.GetOwnerSurface: TComponent;'));
  FRec.Add('n2 the nested stdout really holds the inner class''s name (the outer one''s is auxname)',
    PsMatch(pNest.Out0, 'note first note name portname'));
  TCycDcc.EditFile(TPath.Combine(pLw.Edit, GP), 'function TDemoGagePort.GetName: TComponentName;~begin~  Result := Name;',
    'function TDemoGagePort.GetName: TComponentName;~begin~  Result := ''constant'';');
  var Bl2: TCycBuild:= TCycDcc.Build(FFx.Work, pLw.Dproj);
  FRec.Add('pc3 it still compiles', Bl2.Ok, Bl2.Errors);
  var OutL: string:= TCycDcc.RunProgram(pLw.Dproj);
  FRec.Add('pc4 its stdout DIFFERS from the untouched build (the libwrite compare has teeth)', (OutL <> TCycDcc.NO_EXE) and (OutL <> pLw.Out0));
  TCycDcc.EditFile(TPath.Combine(pTwo.Edit, GP), 'function TDemoGageAux.GetNote: string;~begin~  Result := FNote;',
    'function TDemoGageAux.GetNote: string;~begin~  Result := '''';');
  var Bc: TCycBuild:= TCycDcc.Build(FFx.Work, pTwo.Dproj);
  FRec.Add('pc1 it still compiles', Bc.Ok, Bc.Errors);
  var OutC: string:= TCycDcc.RunProgram(pTwo.Dproj);
  FRec.Add('pc2 its stdout DIFFERS from the untouched build (the compare has teeth)', (OutC <> TCycDcc.NO_EXE) and (OutC <> pTwo.Out0));
  // existing leaf: only the interface it declares differently takes a suffix
  var Lb: string:= FFx.P('leaf-edit');
  EditFiles(Lb);
  PrepTwo(Lb);
  TCycDcc.SetText(TPath.Combine(Lb, 'DemoGagePort.Untangle.pas'), TCycDcc.Nl('unit DemoGagePort.Untangle;~~interface~~type~' +
    '  /// <summary>Another shape under the name.</summary>~  IDemoGagePortSurface = interface~' +
    '    [''{11111111-2222-3333-4444-555555555555}'']~    procedure Other;~  end;~~implementation~~end.~'));
  TCycDcc.EditFile(TPath.Combine(Lb, 'MemberWrite.dpr'), '  DemoGagePort in ''DemoGagePort.pas'',',
    '  DemoGagePort.Untangle in ''DemoGagePort.Untangle.pas'',~  DemoGagePort in ''DemoGagePort.pas'',');
  TCycDcc.EditFile(TPath.Combine(Lb, PROJ), '        <DCCReference Include="DemoGagePort.pas"/>',
    '        <DCCReference Include="DemoGagePort.Untangle.pas"/>~        <DCCReference Include="DemoGagePort.pas"/>');
  var Db: string;
  var Pl: TCycPlan:= PlanFile(TPath.Combine(Lb, PROJ), 'leaf', Db);
  FRec.Add('l1 planned; IDemoGagePortSurface2 and IDemoGageAuxSurface', Pl.Text.Contains(HANDOVER) and
    PsMatch(Pl.Text, '(?m)^\s*IDemoGagePortSurface2 = interface') and PsMatch(Pl.Text, '(?m)^\s*IDemoGageAuxSurface = interface'));
  FRec.Add('l2 the follower applies it', Follow(Pl.FilePath, Lb) = 0);
  var Bl: TCycBuild:= TCycDcc.Build(FFx.Work, TPath.Combine(Lb, PROJ));
  FRec.Add('l3 it builds', Bl.Ok, Bl.Errors);
  FRec.Add('l4 its stdout is byte-identical', TCycDcc.RunProgram(TPath.Combine(Lb, PROJ)) = pTwo.Out0);
end;

function JsonText(const pJson, pPath: string): string;
begin
  Result:= '';
  var J: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    var V: TJSONValue:= (if J = nil then nil else J.FindValue(pPath));
    if V <> nil then
      Result:= V.Value;
  finally
    J.Free;
  end;
end;

function JsonLen(const pJson, pPath: string): Integer;
begin
  Result:= 0;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    var V: TJSONValue:= (if J = nil then nil else J.FindValue(pPath));
    if V is TJSONArray then
      Result:= TJSONArray(V).Count;
  finally
    J.Free;
  end;
end;

procedure TMulti.RunFixApply(const pTwo: TAccepted);
begin
  var FxA: string:= FFx.P('fix-apply');
  EditFiles(FxA);
  PrepTwo(FxA);
  var FolC: string:= FFx.P('fix-compare');
  EditFiles(FolC);
  PrepTwo(FolC);
  var DbA: string:= FFx.P('fix-apply.sqlite');
  TCycDcc.IndexProject(FFx.Work, TPath.Combine(FxA, PROJ), DbA, '');
  var DbC: string;
  var PC: TCycPlan:= PlanFile(TPath.Combine(FolC, PROJ), 'fix-compare', DbC);
  Follow(PC.FilePath, FolC);
  var Err: string;
  var R: TDLProcResult:= RunFix(TPath.Combine(FxA, PROJ), DbA, ['--apply', '--build-in-project', '--no-backup'], '', Err);
  FRec.Add('f1 --fix --apply exits 0', R.ExitCode = 0, 'exit=' + R.ExitCode.ToString);
  FRec.Add('f2 compile ok and verified', (JsonText(R.StdOut, 'cycles[0].compile.status') = 'ok') and
    (JsonText(R.StdOut, 'cycles[0].verified') = 'true'));
  for var N: string in FIX_FILES do
  begin
    var Ta: string:= TPath.Combine(FxA, N);
    var Tb: string:= TPath.Combine(FolC, N);
    FRec.Add('f3 ' + N + ' equals the follower''s bytes', TFile.Exists(Ta) and TFile.Exists(Tb) and (Sha(Ta) = Sha(Tb)));
  end;
  FRec.Add('f4 the fixed copy runs byte-identically', TCycDcc.RunProgram(TPath.Combine(FxA, PROJ)) = pTwo.Out0);
end;

procedure TMulti.RunBreak;
begin
  var FxB: string:= FFx.P('fix-break');
  EditFiles(FxB);
  PrepTwo(FxB);
  var DbB: string:= FFx.P('fix-break.sqlite');
  TCycDcc.IndexProject(FFx.Work, TPath.Combine(FxB, PROJ), DbB, '');
  var Err: string;
  var R2: TDLProcResult:= RunFix(TPath.Combine(FxB, PROJ), DbB, ['--apply', '--no-backup', '--no-reindex'], '1', Err);
  FRec.Add('g1 the seam is active and the run exits 0', (R2.ExitCode = 0) and Err.Contains('TEST BREAK active'), 'exit=' + R2.ExitCode.ToString);
  FRec.Add('g2 one E2015 repair, compile ok', (JsonText(R2.StdOut, 'cycles[0].compile.status') = 'ok') and
    (JsonLen(R2.StdOut, 'cycles[0].repairs') >= 1) and (JsonText(R2.StdOut, 'cycles[0].repairs[0].code') = 'E2015'));
  var Gu: string:= TCycDcc.ReadText(TPath.Combine(FxB, UI));
  FRec.Add('g3 the repaired line casts through the ancestor to the second interface', PsMatch(Gu, 'TComponent\(Sender\) as IDemoGagePortSurface'));
end;

procedure TMulti.RunGolden;
begin
  var Sd: string:= FFx.P('single-edit');
  EditFiles(Sd);
  var Db: string;
  var Sp: TCycPlan:= PlanFile(TPath.Combine(Sd, PROJ), 'single', Db);
  var Golden: string:= TDLPaths.Repo(GOLDEN_REL);
  FRec.Add('h0 the golden exists', TFile.Exists(Golden), Golden);
  if TFile.Exists(Golden) then
  begin
    var Nt: string:= Normal(Sp.Text, Sd);
    FRec.Add('h1 the single-class plan is byte-identical to the f70071d8 golden', Nt = TFile.ReadAllText(Golden, TEncoding.ASCII).Replace(#13#10, #10));
    FRec.Add('h2 the golden really is a member hand-over plan', Nt.Contains(HANDOVER));
  end;
end;

procedure TMulti.RunRefusals;
begin
  for var Z: TRefuse in REFUSE_TAB do
  begin
    var D: string:= FFx.P(Z.Tag + '-edit');
    EditFiles(D);
    PrepRefusal(Z.Tag, D);
    var Db: string;
    var P: TCycPlan:= PlanFile(TPath.Combine(D, PROJ), Z.Tag, Db);
    var T: string:= P.Text;
    FRec.Add(Z.Tag + '1 not cut by member hand-over', not T.Contains(HANDOVER));
    FRec.Add(Z.Tag + '2 the plan refuses ' + Z.Kind, PsMatch(T, 'Fix it: not available -- ' + TRegEx.Escape(Z.Kind)));
    FRec.Add(Z.Tag + '3 the refusal names ' + Z.Names, PsMatch(T, '(?s)refused: ' + TRegEx.Escape(Z.Kind) + '.*' + Z.Names));
    FRec.Add(Z.Tag + '4 no partial plan: no interface of the edge in it', not PsMatch(T, 'IDemoGage(Port|Zed)Surface'));
    var H0: string:= TreeHash(D);
    var Fx0: Integer:= Follow(P.FilePath, D);
    FRec.Add(Z.Tag + '5 the follower writes nothing (exit ' + FOLLOW_EXIT.ToString + ')', TreeHash(D) = H0, 'exit=' + Fx0.ToString);
  end;
end;

procedure TMulti.RunOdds;
begin
  var Nc: string:= FFx.P('noclass-edit');
  EditFiles(Nc);
  TCycDcc.EditFile(TPath.Combine(Nc, GP), PORT_DECL, '  TDemoGagePort = class;~~  /// <summary>Something with a port.</summary>~' +
    '  IDemoHasPort = interface~    [''{11111111-2222-3333-4444-555555555555}'']~    /// <summary>The port.</summary>~' +
    '    function Port: TDemoGagePort;~  end;~~' + PORT_DECL);
  TCycDcc.EditFile(TPath.Combine(Nc, UI), ATTACH_OLD, 'procedure TDemoUIConnect.Attach;~begin~  if (Owner as IDemoHasPort).Port = nil then~' +
    '    Exit;~end;');
  TCycDcc.EditFile(TPath.Combine(Nc, UI), '  if not (Sender is TDemoGagePort) then~    Exit;~  with Sender as TDemoGagePort do~  begin~' +
    '    // Log and LastGage bind to the port; InBuf binds to Self.~    Log.Add(''data '' + InBuf);~' +
    '    Log.Add(Format(''gage now %d'', [LastGage]));~' +
    '    LastGage := 0; // <-- a WRITE through the with: an interface of reads cannot carry it~  end;~', '');
  var Db: string;
  var Ncp: string:= PlanFile(TPath.Combine(Nc, PROJ), 'noclass', Db).Text;
  FRec.Add('c1 the edge refuses other-ref, naming the interface and its line',
    PsMatch(Ncp, 'IDemoHasPort` \(no class\): refused: other-ref -- line \d+ tests or casts against `IDemoHasPort`'), Ncp);
  FRec.Add('c2 the old wording is gone', not Ncp.Contains('names 0 classes'));
  var Pv: string:= FFx.P('private-edit');
  EditFiles(Pv);
  TCycDcc.EditFile(TPath.Combine(Pv, UI), ATTACH_OLD, 'procedure TDemoUIConnect.Attach;~var~  FOwner: Integer;~begin~' +
    '  if not (Owner is TDemoGagePort) then~    Exit;~  with Owner as TDemoGagePort do~  begin~    FOwner := LastGage;~' +
    '    Log.Add(IntToStr(FOwner));~  end;~end;');
  var Pvp: string:= PlanFile(TPath.Combine(Pv, PROJ), 'private', Db).Text;
  FRec.Add('v1 planned by member hand-over (TComponent.FOwner does not refuse it)', Pvp.Contains(HANDOVER));
  FRec.Add('v2 FOwner is not on the interface', not PsMatch(Pvp, 'property FOwner'));
end;

procedure TMulti.Run;
begin
  var Two, Nest, Lw: TAccepted;
  RunAccepted(Two, Nest, Lw);
  RunControls(Two, Nest, Lw);
  RunFixApply(Two);
  RunBreak;
  RunGolden;
  RunRefusals;
  RunOdds;
end;

procedure TDLT4e7CyclefixR2MulticlassDccTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: RAD Studio not installed';
    Exit;
  end;
  if not TS11Lib.Available(True) then
  begin
    FSkip:= 'SKIP: no platform library DB';
    Exit;
  end;
  var Stamp0: string:= TS11Lib.Stamp;
  var Fx: TT4e7Fx:= TT4e7Fx.Create('t4e7multi');
  try
    try
      var Lib: string:= TS11Lib.Path(True);
      FRec.Add(C_S0, TS11Lib.SizeOf(Lib) = TS11Lib.SizeOf(TS11Lib.Source(True)), Lib);
      var Run: TMulti:= TMulti.Create(FRec, Fx, Lib);
      try
        Run.Run;
      finally
        Run.Free;
      end;
    except
      on E: Exception do
        TT4e7.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
  var Stamp1: string:= TS11Lib.Stamp;
  FRec.Add(C_Z9, Stamp0 = Stamp1, 'before [' + Stamp0 + '] after [' + Stamp1 + ']');
end;

procedure TDLT4e7CyclefixR2MulticlassDccTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e7CyclefixR2MulticlassDccTest.TT4e7CyclefixR2MulticlassDccCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e7CyclefixR2MulticlassDccCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e7CyclefixR2MulticlassDccTest);

end.
