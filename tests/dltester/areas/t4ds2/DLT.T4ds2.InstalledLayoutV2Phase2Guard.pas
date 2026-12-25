unit DLT.T4ds2.InstalledLayoutV2Phase2Guard;

/// <summary>Twin of run_installed_layout_v2_phase2_guard.ps1 (installed layout v2, phase 2 and the phase-5 escape value): `manifest migrate` (D plans by default and touches nothing, --apply is refused with the layout OFF or an explicit manifest; A --apply writes the roaming file, RENAMES the exe-side file, keeps every DB path and unknown keys, a re-run has nothing to migrate, an existing roaming file is never overwritten), E6 %VAR% expansion in outDir (N), the roaming library default (L), register-project with no manifest anywhere (C), DRAGLINT_LAYOUT=v1 as OFF (V), and the real manifest locations unchanged (R).</summary>
/// <remarks>22 runner checks -> 22 tests, 1:1 (ids = the runner's Check names). Every engine run uses a FAKE APPDATA/LOCALAPPDATA under the scratch folder and an engine COPY (DLT.T4ds2.LayoutKit TLay; the process environment is restored when the fixture ends). The RED control of the runner (the deployed 1.46.0 engine) has no twin: one engine in the lane. Category t4ds2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_installed_layout_v2_phase2_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds2')]
  TDLT4ds2InstalledLayoutV2Phase2GuardTest = class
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
    procedure T1Phase2Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4ds2.Common,
  DLT.T4ds2.LayoutKit;

const
  IDS: array[0..21] of string = (
    'S1 WorkDir accepted as scratch',
    'S2 positive control: the real APPDATA is refused',
    'A0 baseline (layout OFF): both exe-side sections plan',
    'D1 migrate without --apply plans (outcome migrated, applied false) and touches nothing',
    'D2 --apply with the layout OFF is refused (exit 2, layout-off) and touches nothing',
    'D3 --apply with an explicit manifest is refused (exit 2, explicit) and touches nothing',
    'A1 migrate --apply (v2): exit 0, applied, roaming file written',
    'A2 the exe-side file is RENAMED to .migrated-<date>, byte-identical, not deleted',
    'A3 v2 after migrate: the ROAMING file answers with the same sections and every DB path unchanged',
    'A4 unknown keys survive and includes are absolute',
    'A5 a re-run has nothing to migrate (exit 0)',
    'A6 an existing roaming file is never overwritten (exit 2, target-exists; both files intact)',
    'N1 v2: %DLGUARD_OUT% in outDir expands',
    'N2 OFF: outDir stays literal (today''s behaviour)',
    'N3 v2: an unset name stays literal',
    'L1 v2: a roaming manifest with no outDir puts DBs in LOCALAPPDATA\drag-lint\library',
    'L2 v2: an explicit manifest with no outDir keeps DBs beside itself',
    'C1 OFF: register-project with no manifest creates nothing',
    'C2 v2 dry run creates nothing',
    'C3 v2 --apply creates the roaming manifest with the section, nothing beside the exe',
    'V1 DRAGLINT_LAYOUT=v1 is OFF: the roaming manifest is not read',
    'R1 the real manifest locations did not change');
  V2 = 'DRAGLINT_LAYOUT=v2';
  /// <summary>2.1 N40: layout v2 is the default, so "layout OFF" is the explicit way back.</summary>
  V1 = 'DRAGLINT_LAYOUT=v1';
  EXE_TEXT = '{"_comment":"guard-keep-me","settings":{},"indexes":{"sections":[{"name":"SecArr","include":["src"]},{"name":"SecStr","include":"src"}]}}';
  N_TEXT = '{"settings":{},"indexes":{"outDir":"%%NAME%%\\dbs","sections":[{"name":"SecN","include":["src"]}]}}';

/// <summary>The runners' New-Src: src\Only.pas under a folder.</summary>
procedure NewSrc(const pDir: string);
begin
  TDirectory.CreateDirectory(TPath.Combine(pDir, 'src'));
  TFile.WriteAllText(TPath.Combine(pDir, 'src\Only.pas'), 'unit Only;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10, TEncoding.ASCII);
end;

/// <summary>A field of the run's stdout JSON ('' when it is not JSON).</summary>
function JField(const pR: TDLProcResult; const pKey: string): string;
begin
  var J: TJSONValue:= TLay.JsonOf(pR);
  try
    Result:= TT4s2.Fld(J, pKey);
  finally
    J.Free;
  end;
end;

function Slurp(const pPath: string): string;
begin
  Result:= (if TFile.Exists(pPath) then TFile.ReadAllText(pPath) else '<absent>');
end;

procedure TDLT4ds2InstalledLayoutV2Phase2GuardTest.SetupFixture;  // dl:ok cyclomatic-complexity@9b7b, duplicate-code@58e8 -- REVIEWED 2026-12-06 DTEST4D: one script transcribed check for check from the runner; each check id maps to one FRec.Add in run order and shares the scratch state; REVIEWED 2026-12-06 DTEST4D: the two layout twins open with the same fixture scaffold of their runners (Fx, TLay, scratch checks, fingerprint); the shared parts already live in DLT.T4ds2.LayoutKit
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds2layoutp2');
  var Lay: TLay:= TLay.Create(Fx);
  try
    Lay.ScratchChecks(FRec, Fx.Work, IDS[0], IDS[1]);
    var SrcDir: string:= ExtractFileDir(TT3.Exe);
    var RealBefore: string:= Lay.Fingerprint(SrcDir, Fx.Work);

    // engine A: an exe-side manifest with NO outDir, a relative include array, a string include and an unknown key
    var EngA: string:= Fx.P('engineA');
    var CopyA: string:= TT4s2.CopyEngine(EngA);
    var RoamA: string:= Fx.P('roamA');
    TDirectory.CreateDirectory(RoamA);
    NewSrc(EngA);
    var ExeManifest: string:= TPath.Combine(EngA, 'drag-lint.json');
    TFile.WriteAllText(ExeManifest, EXE_TEXT, TEncoding.ASCII);
    var RoamManifest: string:= TPath.Combine(RoamA, 'drag-lint\drag-lint.json');
    var Renamed: string:= ExeManifest + '.migrated-' + FormatDateTime('yyyy-mm-dd', Now);
    var Base: TPlan:= Lay.Plan(CopyA, RoamA, [V1]);
    FRec.Add(IDS[2], (Length(Base.Dbs) = 2) and Base.Key.Contains('SecArr=') and Base.Key.Contains('SecStr='), Base.Raw);

    // D: refusals and the dry run
    var TreeBefore: string:= TLay.Tree(EngA) + '#' + TLay.Tree(RoamA);
    var R: TDLProcResult:= Lay.Run(CopyA, RoamA, ['manifest', 'migrate', '--json'], []);
    FRec.Add(IDS[3], (R.ExitCode = 0) and (JField(R, 'outcome') = 'migrated') and (JField(R, 'applied') <> 'true') and
      SameText(JField(R, 'target'), RoamManifest) and (TLay.Tree(EngA) + '#' + TLay.Tree(RoamA) = TreeBefore), R.StdOut + R.StdErr);
    R:= Lay.Run(CopyA, RoamA, ['manifest', 'migrate', '--apply', '--json'], [V1]);
    FRec.Add(IDS[4], (R.ExitCode = 2) and (JField(R, 'outcome') = 'layout-off') and (TLay.Tree(EngA) + '#' + TLay.Tree(RoamA) = TreeBefore), R.StdOut + R.StdErr);
    R:= Lay.Run(CopyA, RoamA, ['manifest', 'migrate', '--apply', '--json'], [V2, 'DRAGLINT_MANIFEST=' + ExeManifest]);
    FRec.Add(IDS[5], (R.ExitCode = 2) and (JField(R, 'outcome') = 'explicit') and (TLay.Tree(EngA) + '#' + TLay.Tree(RoamA) = TreeBefore), R.StdOut + R.StdErr);

    // A: the migration
    R:= Lay.Run(CopyA, RoamA, ['manifest', 'migrate', '--apply', '--json'], [V2]);
    FRec.Add(IDS[6], (R.ExitCode = 0) and (JField(R, 'applied') = 'true') and TFile.Exists(RoamManifest), R.StdOut + R.StdErr);
    FRec.Add(IDS[7], not TFile.Exists(ExeManifest) and TFile.Exists(Renamed) and (TFile.ReadAllText(Renamed) = EXE_TEXT), 'renamedTo=' + JField(R, 'renamedTo'));
    var After: TPlan:= Lay.Plan(CopyA, RoamA, [V2]);
    FRec.Add(IDS[8], TFile.Exists(RoamManifest) and not TFile.Exists(ExeManifest) and (After.Key <> '') and (After.Key = Base.Key),
      'before=' + Base.Key + ' after=' + After.Key);
    var RoamText: string:= (if TFile.Exists(RoamManifest) then TFile.ReadAllText(RoamManifest) else '');
    FRec.Add(IDS[9], RoamText.Contains('guard-keep-me') and RoamText.Contains(TPath.Combine(EngA, 'src').Replace('\', '\\')), RoamText);
    R:= Lay.Run(CopyA, RoamA, ['manifest', 'migrate', '--apply', '--json'], [V2]);
    FRec.Add(IDS[10], (R.ExitCode = 0) and (JField(R, 'outcome') = 'nothing-to-migrate'), R.StdOut + R.StdErr);
    TFile.WriteAllText(ExeManifest, EXE_TEXT, TEncoding.ASCII);
    var RoamBefore: string:= Slurp(RoamManifest);
    R:= Lay.Run(CopyA, RoamA, ['manifest', 'migrate', '--apply', '--json'], [V2]);
    FRec.Add(IDS[11], (R.ExitCode = 2) and (JField(R, 'outcome') = 'target-exists') and (RoamBefore <> '<absent>') and
      (TFile.ReadAllText(RoamManifest) = RoamBefore) and (TFile.ReadAllText(ExeManifest) = EXE_TEXT), R.StdOut + R.StdErr);

    // N / L: outDir under v2 (explicit manifests, so the file found is known)
    var NDir: string:= Fx.P('expN');
    NewSrc(NDir);
    var NManifest: string:= TPath.Combine(NDir, 'drag-lint.json');
    TFile.WriteAllText(NManifest, N_TEXT.Replace('%%NAME%%', '%DLGUARD_OUT%'), TEncoding.ASCII);
    var OutRoot: string:= Fx.P('expanded');
    var P1: TPlan:= Lay.Plan(CopyA, RoamA, [V2, 'DRAGLINT_MANIFEST=' + NManifest, 'DLGUARD_OUT=' + OutRoot]);
    FRec.Add(IDS[12], (Length(P1.Dbs) > 0) and TLay.Under(P1.Dbs[0], TPath.Combine(OutRoot, 'dbs')), string.Join(',', P1.Dbs));
    P1:= Lay.Plan(CopyA, RoamA, [V1, 'DRAGLINT_MANIFEST=' + NManifest, 'DLGUARD_OUT=' + OutRoot]);
    FRec.Add(IDS[13], (Length(P1.Dbs) = 1) and P1.Dbs[0].Contains('%DLGUARD_OUT%'), string.Join(',', P1.Dbs));
    TFile.WriteAllText(NManifest, N_TEXT.Replace('%%NAME%%', '%DLGUARD_UNSET%'), TEncoding.ASCII);
    P1:= Lay.Plan(CopyA, RoamA, [V2, 'DRAGLINT_MANIFEST=' + NManifest]);
    FRec.Add(IDS[14], (Length(P1.Dbs) = 1) and P1.Dbs[0].Contains('%DLGUARD_UNSET%'), string.Join(',', P1.Dbs));
    var CopyL: string:= TT4s2.CopyEngine(Fx.P('engineL'));
    var RoamL: string:= Fx.P('roamL');
    var LDir: string:= TPath.Combine(RoamL, 'drag-lint');
    NewSrc(LDir);
    TFile.WriteAllText(TPath.Combine(LDir, 'drag-lint.json'), '{"settings":{},"indexes":{"sections":[{"name":"SecL","include":["src"]}]}}', TEncoding.ASCII);
    P1:= Lay.Plan(CopyL, RoamL, [V2]);
    FRec.Add(IDS[15], (Length(P1.Dbs) > 0) and TLay.Under(P1.Dbs[0], TPath.Combine(Lay.Local, 'drag-lint\library')), string.Join(',', P1.Dbs));
    var XDir: string:= Fx.P('expX');
    NewSrc(XDir);
    var XManifest: string:= TPath.Combine(XDir, 'drag-lint.json');
    TFile.WriteAllText(XManifest, '{"settings":{},"indexes":{"sections":[{"name":"SecX","include":["src"]}]}}', TEncoding.ASCII);
    P1:= Lay.Plan(CopyL, RoamL, [V2, 'DRAGLINT_MANIFEST=' + XManifest]);
    FRec.Add(IDS[16], (Length(P1.Dbs) > 0) and TLay.Under(P1.Dbs[0], XDir), string.Join(',', P1.Dbs));

    // C: register-project with no manifest anywhere (own parent folder: the writer's sibling walk must not find engineA's file)
    var EngC: string:= Fx.P('isoC\engineC');
    var CopyC: string:= TT4s2.CopyEngine(EngC);
    var RoamC: string:= Fx.P('roamC');
    TDirectory.CreateDirectory(RoamC);
    var Proj: string:= TPath.Combine(Lay.Cwd, 'Reg.dproj');
    TFile.WriteAllText(Proj, '<Project><PropertyGroup><MainSource>Reg.dpr</MainSource></PropertyGroup></Project>', TEncoding.ASCII);
    var RoamCManifest: string:= TPath.Combine(RoamC, 'drag-lint\drag-lint.json');
    R:= Lay.Run(CopyC, RoamC, ['register-project', Proj, '--name', 'RegC', '--apply'], [V1]);
    FRec.Add(IDS[17], not TFile.Exists(RoamCManifest) and not TFile.Exists(TPath.Combine(EngC, 'drag-lint.json')), R.StdOut + R.StdErr);
    R:= Lay.Run(CopyC, RoamC, ['register-project', Proj, '--name', 'RegC'], [V2]);
    FRec.Add(IDS[18], not TFile.Exists(RoamCManifest), R.StdOut + R.StdErr);
    R:= Lay.Run(CopyC, RoamC, ['register-project', Proj, '--name', 'RegC', '--apply'], [V2]);
    var CText: string:= (if TFile.Exists(RoamCManifest) then TFile.ReadAllText(RoamCManifest) else '');
    FRec.Add(IDS[19], CText.Contains('"RegC"') and not TFile.Exists(TPath.Combine(EngC, 'drag-lint.json')), R.StdOut + R.StdErr);

    // V: the way back
    P1:= Lay.Plan(CopyL, RoamL, ['DRAGLINT_LAYOUT=v1']);
    FRec.Add(IDS[20], not P1.Key.Contains('SecL='), P1.Raw);
    Lay.RestoreProfile;
    var RealAfter: string:= Lay.Fingerprint(SrcDir, Fx.Work);
    FRec.Add(IDS[21], RealBefore = RealAfter, 'before=' + RealBefore + ' after=' + RealAfter);
  finally
    Lay.Free;
    Fx.Free;
  end;
end;

procedure TDLT4ds2InstalledLayoutV2Phase2GuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds2InstalledLayoutV2Phase2GuardTest.T1Phase2Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1Phase2Check', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds2InstalledLayoutV2Phase2GuardTest);

end.
