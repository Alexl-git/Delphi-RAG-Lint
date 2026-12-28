unit DLT.T4ds2.InstalledLayoutV2Guard;

/// <summary>Twin of run_installed_layout_v2_guard.ps1 (installed layout v2, phase 1): path resolution behind an OFF switch, every engine run on a FAKE APPDATA and LOCALAPPDATA with an engine COPY. S scratch guard; O switch OFF (exe-side manifest answers, fatal log beside the exe, unknown value still OFF); V DRAGLINT_LAYOUT=v2 (APPDATA wins, outDir resolves against the folder found in, fatal log in LOCALAPPDATA, fallback to the exe side); E explicit DRAGLINT_MANIFEST; F --manifest beats the env var and children inherit it; W register-project writes the file the read answered; M nothing moved; R the real manifest locations did not change.</summary>
/// <remarks>21 runner checks -> 21 tests, 1:1 (ids = the runner's Check names). Engine = a copy of the lane engine (exe, DLLs, rules\) under the scratch folder, spawned by path; the process environment is changed per call by DLT.T4ds2.LayoutKit TLay and restored when the fixture ends. The real-location stamps are read-only stats. Category t4ds2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_installed_layout_v2_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds2')]
  TDLT4ds2InstalledLayoutV2GuardTest = class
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
    procedure T1LayoutCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4ds2.Common,
  DLT.T4ds2.LayoutKit;

const
  IDS: array[0..20] of string = (
    'S1 WorkDir accepted as scratch',
    'S2 positive control: the real APPDATA is refused',
    'O1 OFF: the exe-side manifest answers, APPDATA ignored',
    'O2 an unknown switch value stays OFF',
    'O3 OFF: the fatal log is beside the exe',
    'M1 manifest where --json answers and creates nothing',
    'V1 v2: APPDATA wins over the exe side',
    'V2 v2: a relative outDir resolves against the folder the file was FOUND in',
    'V2a where: origin appdata, layout v2, log + library dirs under LOCALAPPDATA',
    'V3 v2: the fatal log lands in LOCALAPPDATA\drag-lint\logs',
    'V4 v2: no APPDATA manifest falls back to the exe side',
    'E1 explicit wins with the switch OFF',
    'E2 explicit wins over APPDATA in v2',
    'E3 a missing explicit file never falls through to another manifest',
    'E4 and it is named on stderr',
    'F1 --manifest beats DRAGLINT_MANIFEST',
    'F2 a real index --all --manifest reaches the section (children inherit it)',
    'W1 v2: register-project writes the APPDATA manifest',
    'W2 v2: register-project leaves the exe side alone',
    'M2 nothing moved: the exe-side manifest is still there and answers once the switch is off',
    'R1 the real manifest locations and fatal logs did not change');
  V2 = 'DRAGLINT_LAYOUT=v2';
  /// <summary>2.1 N40: layout v2 is the default, so "switch OFF" is the explicit way back.</summary>
  V1 = 'DRAGLINT_LAYOUT=v1';
  { a folder where a file is to be written: a fault whose text names the path. An unknown option leaves nothing in the fatal log since 2.11 }
  FATAL_MARK = 'folder-for-the-guard';

/// <summary>The runners' New-Manifest: src\Only.pas and a drag-lint.json with one section (relative outDir OUT) in a folder.</summary>
function NewManifest(const pDir, pSection: string): string;
begin
  TDirectory.CreateDirectory(TPath.Combine(pDir, 'src'));
  TFile.WriteAllText(TPath.Combine(pDir, 'src\Only.pas'), 'unit Only;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10, TEncoding.ASCII);
  Result:= TPath.Combine(pDir, 'drag-lint.json');
  TFile.WriteAllText(Result, '{"settings":{},"indexes":{"outDir":"OUT","sections":[{"name":"' + pSection + '","include":["src"]}]}}', TEncoding.ASCII);
end;

/// <summary>The runners' `$p.Names -join ','` / `-contains`.</summary>
function NamesText(const pNames: TArray<string>): string;
begin
  Result:= string.Join(',', pNames);
end;

function NamesHave(const pNames: TArray<string>; const pName: string): Boolean;
begin
  Result:= False;
  for var N: string in pNames do
    if N = pName then
      Exit(True);
end;

procedure TDLT4ds2InstalledLayoutV2GuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds2layoutv2');
  var Lay: TLay:= TLay.Create(Fx);
  try
    Lay.ScratchChecks(FRec, Fx.Work, IDS[0], IDS[1]);
    var SrcDir: string:= ExtractFileDir(TT3.Exe);
    var FolderName: string:= FATAL_MARK + '-' + GetCurrentProcessId.ToString;
    var BadFlag: string:= FolderName + '"'; // in quotes only on the first line of an entry, the run-time library repeats the path below
    var RealBefore: string:= Lay.Fingerprint(SrcDir, BadFlag);
    var EngineDir: string:= Fx.P('engine');
    var FakeRoam: string:= Fx.P('fake-appdata');
    var Other: string:= Fx.P('other');
    var Copy: string:= TT4s2.CopyEngine(EngineDir);
    TDirectory.CreateDirectory(FakeRoam);
    var ExeManifest: string:= NewManifest(EngineDir, 'FromExe');
    var RoamDir: string:= TPath.Combine(FakeRoam, 'drag-lint');
    var RoamManifest: string:= NewManifest(RoamDir, 'FromAppData');
    var ExpManifest: string:= NewManifest(Other, 'FromExplicit');
    var FlagDir: string:= Fx.P('flag');
    var FlagManifest: string:= NewManifest(FlagDir, 'FromFlag');
    var FatalBesideExe: string:= TPath.Combine(EngineDir, 'drag-lint-fatal.log');
    var FatalInLogs: string:= TPath.Combine(Lay.Local, 'drag-lint\logs\drag-lint-fatal.log');

    var IndexFile: string:= Fx.P('only.sqlite');
    var Target: string:= Fx.P(FolderName);
    TDirectory.CreateDirectory(Target);
    Lay.Run(Copy, FakeRoam, ['index', TPath.Combine(Other, 'src\Only.pas'), '--db', IndexFile, '--library-db', 'none'], [V1]);
    var FatalRun: TArray<string>:= ['export', 'enums', '--db', IndexFile, '--out', Target];

    // O: switch OFF is today's behaviour
    var P1: TPlan:= Lay.Plan(Copy, FakeRoam, [V1]);
    FRec.Add(IDS[2], NamesText(P1.Names) = 'FromExe', P1.Raw);
    P1:= Lay.Plan(Copy, FakeRoam, ['DRAGLINT_LAYOUT=v3']);
    FRec.Add(IDS[3], NamesText(P1.Names) = 'FromExe', P1.Raw);
    Lay.Run(Copy, FakeRoam, FatalRun, [V1]);
    FRec.Add(IDS[4], TFile.Exists(FatalBesideExe) and not TFile.Exists(FatalInLogs), '');

    // M1: where creates nothing
    var Before: string:= TLay.Tree(Lay.Local);
    var WhereRun: TDLProcResult:= Lay.Run(Copy, FakeRoam, ['manifest', 'where', '--json'], [V2]);
    var W: TJSONValue:= TLay.JsonOf(WhereRun);
    var After: string:= TLay.Tree(Lay.Local);
    FRec.Add(IDS[5], (W <> nil) and (Before = After), 'before=[' + Before + '] after=[' + After + ']');

    // V: v2
    P1:= Lay.Plan(Copy, FakeRoam, [V2]);
    FRec.Add(IDS[6], NamesText(P1.Names) = 'FromAppData', P1.Raw);
    FRec.Add(IDS[7], (Length(P1.Dbs) > 0) and TLay.Under(P1.Dbs[0], TPath.Combine(RoamDir, 'OUT')), string.Join(',', P1.Dbs));
    try
      if W <> nil then
        FRec.Add(IDS[8], SameText(TT4s2.Fld(W.FindValue('manifest'), 'origin'), 'appdata') and SameText(TT4s2.Fld(W, 'layout'), 'v2') and
          SameText(TT4s2.Fld(W, 'logDir'), TPath.Combine(Lay.Local, 'drag-lint\logs')) and
          SameText(TT4s2.Fld(W, 'libraryDir'), TPath.Combine(Lay.Local, 'drag-lint\library')), W.ToJSON)
      else
        FRec.Add(IDS[8], False, 'where did not answer');
    finally
      W.Free;
    end;
    Lay.Run(Copy, FakeRoam, FatalRun, [V2]);
    FRec.Add(IDS[9], TFile.Exists(FatalInLogs), '');
    var Hidden: string:= RoamManifest + '.guard-hidden';
    TFile.Move(RoamManifest, Hidden);
    try
      P1:= Lay.Plan(Copy, FakeRoam, [V2]);
    finally
      TFile.Move(Hidden, RoamManifest);
    end;
    FRec.Add(IDS[10], NamesText(P1.Names) = 'FromExe', P1.Raw);

    // E: explicit
    P1:= Lay.Plan(Copy, FakeRoam, ['DRAGLINT_MANIFEST=' + ExpManifest]);
    FRec.Add(IDS[11], NamesText(P1.Names) = 'FromExplicit', P1.Raw);
    P1:= Lay.Plan(Copy, FakeRoam, ['DRAGLINT_MANIFEST=' + ExpManifest, V2]);
    FRec.Add(IDS[12], NamesText(P1.Names) = 'FromExplicit', P1.Raw);
    var Missing: string:= TPath.Combine(Other, 'no-such-manifest.json');
    P1:= Lay.Plan(Copy, FakeRoam, ['DRAGLINT_MANIFEST=' + Missing]);
    FRec.Add(IDS[13], not NamesHave(P1.Names, 'FromExe') and not NamesHave(P1.Names, 'FromAppData'), P1.Raw);
    FRec.Add(IDS[14], P1.Raw.Contains(Missing), P1.Raw);

    // F: the flag
    P1:= Lay.Plan(Copy, FakeRoam, ['DRAGLINT_MANIFEST=' + ExpManifest], ['--manifest', FlagManifest]);
    FRec.Add(IDS[15], NamesText(P1.Names) = 'FromFlag', P1.Raw);
    var R: TDLProcResult:= Lay.Run(Copy, FakeRoam, ['index', '--all', '--manifest', FlagManifest], []);
    var FlagDb: string:= TPath.Combine(FlagDir, 'OUT\FromFlag.sqlite');
    FRec.Add(IDS[16], TFile.Exists(FlagDb) and not TDirectory.Exists(TPath.Combine(EngineDir, 'OUT')), R.StdOut + R.StdErr);

    // W: writers follow the reader
    var Proj: string:= TPath.Combine(Lay.Cwd, 'Reg.dproj');
    TFile.WriteAllText(Proj, '<Project><PropertyGroup><MainSource>Reg.dpr</MainSource></PropertyGroup></Project>', TEncoding.ASCII);
    var ExeBefore: string:= TFile.ReadAllText(ExeManifest);
    R:= Lay.Run(Copy, FakeRoam, ['register-project', Proj, '--name', 'RegW1', '--apply'], [V2]);
    FRec.Add(IDS[17], TFile.ReadAllText(RoamManifest).Contains('RegW1'), R.StdOut + R.StdErr);
    FRec.Add(IDS[18], TFile.ReadAllText(ExeManifest) = ExeBefore, '');

    // M2 / R1
    P1:= Lay.Plan(Copy, FakeRoam, [V1]);
    FRec.Add(IDS[19], NamesText(P1.Names) = 'FromExe', P1.Raw);
    Lay.RestoreProfile;
    var RealAfter: string:= Lay.Fingerprint(SrcDir, BadFlag);
    FRec.Add(IDS[20], (RealBefore = RealAfter) and (TLay.MarkedLines(FatalInLogs, BadFlag) = 1) and (TLay.MarkedLines(FatalBesideExe, BadFlag) = 1), 'before=' + RealBefore + ' after=' + RealAfter);
  finally
    Lay.Free;
    Fx.Free;
  end;
end;

procedure TDLT4ds2InstalledLayoutV2GuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds2InstalledLayoutV2GuardTest.T1LayoutCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LayoutCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds2InstalledLayoutV2GuardTest);

end.
