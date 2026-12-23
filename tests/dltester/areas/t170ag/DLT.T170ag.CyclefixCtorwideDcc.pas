unit DLT.T170ag.CyclefixCtorwideDcc;

/// <summary>Twin of the retired tests/autotest/run_cyclefix_ctorwide_dcc.ps1: E-CTORINV-LOADER phase 1, `cycles --plan|--fix --ctor-wide`, the wider
/// constructor-inversion whitelist (off by default): the flag off still refuses, the four wide shapes (w1-w4, w5 data module) plan, apply through the dcc
/// gate, rebuild and print byte-identical stdout, a pointer-assignment positive control changes stdout, `--part all` forwards the flag (pa1) and does not
/// apply without it (pa0), an implementation edge keeps the cycle while its sites still apply (hub), five shapes stay refused with the flag (n1-n5).</summary>
/// <remarks>31 checks -> 31 tests, check for check. Fixture: tests\fixtures\cyclefix\ctorwide with a generated CtorWide.dproj (the WideDm module carries its
/// Form / DesignClass element). Every msbuild goes through the dcc gate; `cycles --fix --apply` is a spawned engine under the same gate; the platform
/// library DB is passed read only (the runner copied it). RAD Studio or the library DB missing records the runner's SKIP text for every id. Category t170ag.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_ctorwide_dcc.ps1 twin.</summary>
  [TestFixture]
  [Category('t170ag')]
  TDLT170agCyclefixCtorwideDccTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole runner script once and records every Check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT170agCyclefixCtorwideDccCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T4e6.Common,
  DLT.T170ag.Common,
  DLT.T170ag.Dcc,  // dl:unit DLT.T170ag.Dcc accepted
  DLT.T170ag.Ps02Common;

const
  PROJECT = 'CtorWide.dproj';
  WIDE_UNITS: array[0..4] of string = ('Wide.Sink', 'WideDm', 'Wide.Proc', 'Wide.Worker', 'WideHub');
  NO_CYCLE = 'No circular|0 circular|no circular';
  REFUSED_TAGS: array[0..4] of string = ('n1', 'n2', 'n5', 'n3', 'n4');
  APPLY_MID: array[0..5] of string = ('--ctor-wide', '--no-backup', '--build-timeout', '600', '--cycle', '1');
  PART_MID: array[0..3] of string = ('--part', 'all', '--ctor-wide', '--no-backup');
  PART_MID_OFF: array[0..2] of string = ('--part', 'all', '--no-backup');
  HUB_NEW = 'NewTWideWorkerPtr(';

function Ids: TArray<string>;
begin
  Result:= ['off1', 'wide0', 'wide0b', 'wide1', 'wide2', 'wide3', 'wide4', 'wide5', 'wide5b', 'wide6', 'wide7', 'wide8', 'wide9', 'pc1a', 'pc1b',
    'pa1', 'pa0', 'hub0', 'hub1', 'hub2', 'hub3'];
  for var T: string in REFUSED_TAGS do
    Result:= Result + [T + '1', T + '2'];
end;

procedure NewTree(const pDir: string);
begin
  TDirectory.CreateDirectory(pDir);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\fixtures\cyclefix\ctorwide')) do
    TFile.Copy(F, TPath.Combine(pDir, TPath.GetFileName(F)), True);
  var Pj: string:= TFile.ReadAllText(TDLPaths.Repo('tests\fixtures\cyclefix\r1extend\R1Extend.dproj'));
  Pj:= Pj.Replace('R1Extend', 'CtorWide').Replace('{5A1C7E94-2B6D-4F03-8C9A-7E3B1D0F2A85}', '{2E6D1F70-8B3C-4A59-9D21-6C7F0A4E3B18}');
  Pj:= TRegEx.Replace(Pj, '(?m)^\s*<DCCReference Include="[^"]+"/>\r?\n', '');
  var Refs: string:= '';
  for var K: Integer:= 0 to High(WIDE_UNITS) do
  begin
    if K > 0 then
      Refs:= Refs + #13#10'        ';  // dl:ok concat-in-loop@3c01 -- REVIEWED 2026-12-23 LINTSWEEP24: TESTCONVAG: five short fixture lines
    Refs:= Refs + (if WIDE_UNITS[K] = 'WideDm' then '<DCCReference Include="WideDm.pas">'#13#10'            <Form>WideDmInst</Form>'#13#10'            <DesignClass>TDataModule</DesignClass>'#13#10'        </DCCReference>' else '<DCCReference Include="' + WIDE_UNITS[K] + '.pas"/>');  // dl:ok concat-in-loop@71a2 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: builds a short fixture or diagnostic string from a handful of items
  end;
  Pj:= Pj.Replace('</DelphiCompile>', '</DelphiCompile>'#13#10'        ' + Refs);
  TAgDcc.SetText(TPath.Combine(pDir, PROJECT), Pj);
end;

/// <summary>The --part all trees use undotted unit names (--unit does not take a dotted stem): text and file names rewritten.</summary>
procedure Undot(const pDir: string);
begin
  for var F: string in TDirectory.GetFiles(pDir) do
  begin
    var Txt: string:= TFile.ReadAllText(F).Replace('Wide.Sink', 'WideSink').Replace('Wide.Proc', 'WideProc').Replace('Wide.Worker', 'WideWorker');
    TFile.WriteAllText(F, Txt, TEncoding.ASCII);
    var Name: string:= TPath.GetFileName(F);
    if Name.StartsWith('Wide.') then
      TFile.Move(F, TPath.Combine(pDir, Name.Replace('Wide.', 'Wide')));
  end;
end;

function Plan(pFx: TT4e6Fx; const pDir, pTag: string; pWide: Boolean): string;
begin
  var Code: Integer;
  if pWide then
    Result:= TPs02.PlanOf(pFx, TPath.Combine(pDir, PROJECT), pTag, TPs02.LibDb, ['--ctor-wide'], Code)
  else
    Result:= TPs02.PlanOf(pFx, TPath.Combine(pDir, PROJECT), pTag, TPs02.LibDb, [], Code);
end;

function Refusal(const pPlan: string): string;
begin
  Result:= TAgDcc.RefusalLine(pPlan);
end;

procedure RunWide(pRec: TC4Rec; pFx: TT4e6Fx);
begin
  var Base: string:= pFx.P('wide-base');
  var Edit: string:= pFx.P('wide-edit');
  NewTree(Base);
  NewTree(Edit);
  var Errs: string;
  var Built1: Boolean:= TAgDcc.Build(pFx, TPath.Combine(Base, PROJECT), Errs);
  pRec.Add('wide0', Built1, Errs);
  var Out0: string:= TAgDcc.ProgramOut(TPath.Combine(Base, PROJECT));
  pRec.Add('wide0b', Out0.Contains('[dm] streamed TWideDm Src'), 'the untouched run prints the line of the .dfm OnCreate');
  var Pt: string:= Plan(pFx, Edit, 'wide-plan', True);
  pRec.Add('wide1', Pt.Contains('**Constructor inversion:**') and not Pt.Contains('Fix it: not available'), Refusal(Pt));
  var Sites: string:= TPs02.Sites(Pt);
  pRec.Add('wide2', Sites = 'TWideDm,TWideProc,TWideWorker', Sites);
  var ApExit: Integer;
  var ApOut: string;
  TPs02.ApplyOf(pFx, TPath.Combine(Edit, PROJECT), 'wide-apply', APPLY_MID, ApExit, ApOut);
  pRec.Add('wide3', ApExit = 0, 'exit=' + IntToStr(ApExit) + ' ' + TAgDcc.TailLines(ApOut, 4));  // dl:ok magic-literal@0790 -- REVIEWED 2026-12-23 LINTSWEEP24: TESTCONVAG: the runner's tail-line count
  var Hub: string:= TFile.ReadAllText(TPath.Combine(Edit, 'WideHub.pas'));
  var Prc: string:= TFile.ReadAllText(TPath.Combine(Edit, 'Wide.Proc.pas'));
  pRec.Add('wide4', Hub.Contains('FWorkers.Add(NewTWideWorkerPtr(I, FSink))') and TAg.Rx(Hub, 'TObjectList<TWideWorkerBase>'), 'w4 the list holds the base class and Add takes the pointer');
  pRec.Add('wide5', TAg.Rx(Prc, 'FDm_A\s*\.GId := pId'), 'w1 the store through the slot stands');
  var Lf: string:= TFile.ReadAllText(TPath.Combine(Edit, 'WideDm.Untangle.pas'));
  pRec.Add('wide5b', TAg.Rx(Lf, '(?s)public.*GId\s*:'), 'w1 the stored field is public in the base class');
  pRec.Add('wide6', TFile.ReadAllText(TPath.Combine(Edit, 'Wide.Worker.pas')).Contains('procedure Execute; override;'), 'w3 Execute stays an override in the class');
  var Cy: string:= TAgDcc.CyclesText(pFx, TPath.Combine(Edit, PROJECT), 'wide-after', False);
  pRec.Add('wide7', TAg.Rx(Cy, NO_CYCLE), Cy.Trim);
  var Built2: Boolean:= TAgDcc.Build(pFx, TPath.Combine(Edit, PROJECT), Errs);
  pRec.Add('wide8', Built2, Errs);
  var Out1: string:= TAgDcc.ProgramOut(TPath.Combine(Edit, PROJECT));
  pRec.Add('wide9', (Out0 <> AG_NO_EXE) and (Out1 = Out0), 'stdout of the applied build differs');
  // positive control: the applied tree with a pointer assignment removed
  TAgDcc.MustEdit(TPath.Combine(Edit, 'Wide.Worker.pas'), '  NewTWideWorkerPtr := NewTWideWorker;', '');
  var Built3: Boolean:= TAgDcc.Build(pFx, TPath.Combine(Edit, PROJECT), Errs);
  pRec.Add('pc1a', Built3, Errs);
  var OutC: string:= TAgDcc.ProgramOut(TPath.Combine(Edit, PROJECT));
  pRec.Add('pc1b', (OutC <> AG_NO_EXE) and (OutC <> Out0), 'stdout must DIFFER (the compare has teeth)');
end;

procedure RunPartAll(pRec: TC4Rec; pFx: TT4e6Fx);
begin
  var Pa: string:= pFx.P('pa-edit');
  NewTree(Pa);
  Undot(Pa);
  var ApExit: Integer;
  var ApOut: string;
  TPs02.ApplyOf(pFx, TPath.Combine(Pa, PROJECT), 'pa', PART_MID, ApExit, ApOut);
  pRec.Add('pa1', TFile.ReadAllText(TPath.Combine(Pa, 'WideHub.pas')).Contains(HUB_NEW), '--part all applies through the flag, exit=' + IntToStr(ApExit));
  // pa1's positive control: the same run WITHOUT --ctor-wide must not apply the wide site
  var Pn: string:= pFx.P('pa-noflag');
  NewTree(Pn);
  Undot(Pn);
  TPs02.ApplyOf(pFx, TPath.Combine(Pn, PROJECT), 'pn', PART_MID_OFF, ApExit, ApOut);
  pRec.Add('pa0', not TFile.ReadAllText(TPath.Combine(Pn, 'WideHub.pas')).Contains(HUB_NEW), 'without the flag --part all does NOT apply the wide site, exit=' + IntToStr(ApExit));
end;

procedure RunHub(pRec: TC4Rec; pFx: TT4e6Fx);
begin
  var H: string:= pFx.P('hub-edit');
  NewTree(H);
  var HubP: string:= TPath.Combine(H, 'WideHub.pas');
  TAgDcc.MustEdit(HubP, 'implementation'#10#10'uses'#10'  System.SysUtils;', 'implementation'#10#10'uses'#10'  System.SysUtils,'#10'  WideDm;');
  TAgDcc.MustEdit(HubP, '  FSink := TWideSink.Create;', '  FSink := TWideSink.Create;'#10'  Writeln(TWideDm.ClassName);');
  var HBase: string:= pFx.P('hub-base');
  NewTree(HBase);
  TFile.Copy(HubP, TPath.Combine(HBase, 'WideHub.pas'), True);
  var Errs: string;
  var Hb: Boolean:= TAgDcc.Build(pFx, TPath.Combine(HBase, PROJECT), Errs);
  var HOut: string:= TAgDcc.ProgramOut(TPath.Combine(HBase, PROJECT));
  pRec.Add('hub0', Hb, Errs);
  var Pt: string:= Plan(pFx, H, 'hub-plan', True);
  var Sites: string:= TPs02.Sites(Pt);
  var ApExit: Integer;
  var ApOut: string;
  TPs02.ApplyOf(pFx, TPath.Combine(H, PROJECT), 'hub-apply', APPLY_MID, ApExit, ApOut);
  var Hb1: Boolean:= TAgDcc.Build(pFx, TPath.Combine(H, PROJECT), Errs);
  var Cy: string:= TAgDcc.CyclesText(pFx, TPath.Combine(H, PROJECT), 'hub-after', False);
  pRec.Add('hub1', Hb1 and TFile.ReadAllText(HubP).Contains(HUB_NEW), 'exit=' + IntToStr(ApExit) + ' planned sites ' + Sites + ' ' + Errs);
  pRec.Add('hub2', not TAg.Rx(Cy, NO_CYCLE), 'the cycle is NOT gone (planned <> cut): ' + Cy.Trim);
  var HOut1: string:= TAgDcc.ProgramOut(TPath.Combine(H, PROJECT));
  pRec.Add('hub3', (HOut <> AG_NO_EXE) and (HOut1 = HOut), 'stdout of the applied hub build differs');
end;

procedure RunRefused(pRec: TC4Rec; pFx: TT4e6Fx);
const
  FILES: array[0..4] of string = ('Wide.Proc.pas', 'Wide.Proc.pas', 'Wide.Proc.pas', 'WideHub.pas', 'WideHub.pas');
  OLDS: array[0..4] of string = ('  FDm_A  .Free;', '  FDm_A  .Free;', '  FDm_A  .Free;', '    FWorkers.OwnsObjects := True;', '    FWorkers.OwnsObjects := True;');
  LINES: array[0..4] of string = ('Wide.Proc.pas:', 'Wide.Proc.pas:', 'is published', 'WideHub.pas:', 'WideHub.pas:');
var
  News: array[0..4] of string;
begin
  News[0]:= '  FDm_A  .Tag := 1;'#10'  FDm_A  .Free;';
  News[1]:= '  TWideDm.Create(nil).Free;'#10'  FDm_A  .Free;';
  News[2]:= '  Writeln(FDm_A.Src.Name);'#10'  FDm_A  .Free;';
  News[3]:= '    FWorkers.Extract(W);'#10'    FWorkers.OwnsObjects := True;';
  News[4]:= '    W := FWorkers.First;'#10'    FWorkers.OwnsObjects := True;';
  for var K: Integer:= 0 to High(REFUSED_TAGS) do
  begin
    var D: string:= pFx.P(REFUSED_TAGS[K] + '-edit');
    NewTree(D);
    TAgDcc.MustEdit(TPath.Combine(D, FILES[K]), OLDS[K], News[K]);
    var Pt: string:= Plan(pFx, D, REFUSED_TAGS[K], True);
    pRec.Add(REFUSED_TAGS[K] + '1', TAg.Rx(Pt, 'refused: ctor-inversion-surface -- '), Refusal(Pt));
    pRec.Add(REFUSED_TAGS[K] + '2', TAg.Rx(Pt, 'ctor-inversion-surface -- .*' + TRegEx.Escape(LINES[K])), 'it names ' + LINES[K]);
  end;
end;

procedure TDLT170agCyclefixCtorwideDccTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= TAgDcc.SkipReason;
  if FSkip <> '' then
    Exit;
  var Fx: TT4e6Fx:= TT4e6Fx.Create('t170agctorwide');
  try
    var Off: string:= Fx.P('off');
    NewTree(Off);
    var Pt: string:= Plan(Fx, Off, 'off', False);
    FRec.Add('off1', Pt.Contains('Fix it: not available -- ctor-inversion-surface'), 'without the flag the plan refuses ctor-inversion-surface');
    RunWide(FRec, Fx);
    RunPartAll(FRec, Fx);
    RunHub(FRec, Fx);
    RunRefused(FRec, Fx);
  finally
    Fx.Free;
  end;
end;

procedure TDLT170agCyclefixCtorwideDccTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170agCyclefixCtorwideDccTest.TT170agCyclefixCtorwideDccCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT170agCyclefixCtorwideDccCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT170agCyclefixCtorwideDccTest);

end.
