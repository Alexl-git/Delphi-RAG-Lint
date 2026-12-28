unit DLT.Ps2507.CycLoaderGate;

/// <summary>Twin of run_v1511_CYC_loader_gate.ps1 (v1511 CYC, T06): `cycles --fix --hub-surface --apply` on a group of 78 units goes through the compile gate.</summary>
/// <remarks>Same checks as the runner, one test each (4): l0 dry run (--no-compile) plans the 78-unit group with R3, 76 spokes, the group breaks, mechanical; l1 --apply exits 0 with build 1 and build 2 on stderr; l2 `Applied: N file(s) written, 1 new; compile ok` and the new hub unit exists; l3 the re-indexed cycles output matches the prediction.
/// The runner took a copy of a private application. The project is generated now (HubLab: a component as hub, 76 spokes, one unit that is in the group and no spoke), so the checks run on every computer with RAD Studio; without it they are SKIPs. Category ps2507.</remarks>
interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1511_CYC_loader_gate.ps1 twin.</summary>
  [TestFixture]
  [Category('ps2507')]
  TDLPs2507CycLoaderGateTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the scenario once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TPs2507CycLoaderGateCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Compiler,
  DLT.Process,
  DLT.Paths,
  DLT.Ps2507.Lab;

const
  ID_L0 = 'l0';
  ID_L1 = 'l1';
  ID_L2 = 'l2';
  ID_L3 = 'l3';
  SPOKES = 76;
  HUB = 'HubLab.Main';
  EXTRA = 'HubLab.Extra';
  APPLY_TIMEOUT_MS = 2_700_000;
  INDEX_TIMEOUT_MS = 1_200_000;
  BUILD_TIMEOUT_S = '1800';
  GROUP_RX = '## Group \d+ \(78 units\): hub-surface recipe R3';
  APPLIED_RX = 'Applied: \d+ file\(s\) written, 1 new; compile ok';
  VERIFIED = 'Verified: the re-indexed `cycles` output matches the prediction';

/// <summary>Writes the project: the hub calls every spoke, every spoke reads the hub's global, and one more unit closes a circle through a spoke.</summary>
/// <param name="pRoot">Folder, must exist.</param>
/// <returns>Its .dproj.</returns>
function PutHubProject(const pRoot: string): string;
begin
  var Names: TArray<string>:= [];
  var Calls: TArray<string>:= [];
  for var I: Integer:= 1 to SPOKES do
  begin
    var Name: string:= Format('HubLab.Spoke%.2d', [I]);
    var Run: string:= Format('Run%.2d', [I]);
    Names:= Names + [Name];
    Calls:= Calls + [Format('  %s.%s;', [Name, Run])];
    PutLab(pRoot, Name + '.pas', ['unit ' + Name + ';', '', 'interface', '', 'procedure ' + Run + ';', '', 'implementation', '', 'uses', '  ' + HUB + ';', '',
      'procedure ' + Run + ';', 'begin', '  Inc(LabMain.Count);', '  if LabMain.Count > 1000 then LabMain.Step;', 'end;', '', 'end.']);
  end;
  PutLab(pRoot, EXTRA + '.pas', ['unit ' + EXTRA + ';', '', 'interface', '', 'procedure RunExtra;', '', 'implementation', '', 'uses', '  HubLab.Spoke01;', '',
    'procedure RunExtra;', 'begin', '  Run01;', 'end;', '', 'end.']);
  PutLab(pRoot, HUB + '.pas', ['unit ' + HUB + ';', '', 'interface', '', 'uses', '  System.Classes;', '', 'type', '  TLabMain = class(TComponent)', '  public',
    '    Count: Integer;', '    procedure Step;', '  end;', '', 'var', '  LabMain: TLabMain;', '', 'implementation', '', 'uses',
    '  ' + string.Join(','#13#10'  ', Names + [EXTRA]) + ';', '', 'procedure TLabMain.Step;', 'begin', string.Join(#13#10, Calls), '  RunExtra;', 'end;', '', 'end.']);
  Result:= PutLabProject(pRoot, 'HubLab', [HUB, EXTRA] + Names, ['  LabMain:= TLabMain.Create(nil);', '  LabMain.Free;']);
end;

procedure TDLPs2507CycLoaderGateTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Why: string:= if not TFile.Exists(STUDIO_RSVARS) then 'no RAD Studio (' + STUDIO_RSVARS + ')' else if TDLPaths.EngineExe = '' then 'no engine exe' else '';
  if Why <> '' then
  begin
    for var Id: string in [ID_L0, ID_L1, ID_L2, ID_L3] do
      FRec.Add(Id, True, 'SKIP: ' + Why);
    Exit;
  end;
  var Fx: TC4Fx:= TC4Fx.Create('ps2507cyc');
  try
    var Eng: string:= TDLPaths.EngineExe;
    var Root: string:= Fx.P('hub');
    TDirectory.CreateDirectory(Root);
    var Dproj: string:= PutHubProject(Root);
    var Db: string:= Fx.P('hub.sqlite');
    TDLProcess.Run(Eng, ['index', '--project', Dproj, '--db', Db, '--library-db', 'none', '--rule-cache-warm', 'off'], Fx.Work, INDEX_TIMEOUT_MS);
    var Common: TArray<string>:= ['cycles', '--fix', '--hub-surface', '--project', Dproj, '--db', Db, '--library-db', 'none', '--platform', 'win32', '--unit', HUB];
    var Dry: TDLProcResult:= TDLProcess.Run(Eng, Common + ['--no-compile', '--format', 'text'], Fx.Work, APPLY_TIMEOUT_MS);
    var App: TDLProcResult:= TDLProcess.Run(Eng, Common + ['--apply', '--rsvars', TDLPaths.Repo('build\rsvars64.bat'), '--build-timeout', BUILD_TIMEOUT_S, '--format', 'text'],
      Fx.Work, APPLY_TIMEOUT_MS);
    FRec.Add(ID_L0, (Dry.ExitCode = 0) and TRegEx.IsMatch(Dry.StdOut, GROUP_RX) and Dry.StdOut.Contains('- spokes: 76 rewritten')
      and Dry.StdOut.Contains('- prediction: the group breaks') and Dry.StdOut.Contains('Verdict: mechanical'),
      'l0 dry run: R3 plans the 78-unit group, 76 spokes, the group breaks, mechanical; exit=' + IntToStr(Dry.ExitCode) + ' ' + Dry.StdOut);
    FRec.Add(ID_L1, (App.ExitCode = 0) and App.StdErr.Contains('baseline build -- started') and App.StdErr.Contains('build after the edit -- started'),
      'l1 --apply: exit 0, build 1 and build 2 both ran; exit=' + IntToStr(App.ExitCode) + ' out=' + App.StdOut + ' err=' + App.StdErr);
    FRec.Add(ID_L2, TRegEx.IsMatch(App.StdOut, APPLIED_RX) and TFile.Exists(TPath.Combine(Root, HUB + '.Hub.pas')),
      'l2 applied, compile ok, the new hub unit exists; ' + App.StdOut);
    FRec.Add(ID_L3, App.StdOut.Contains(VERIFIED), 'l3 re-indexed: the cycles output matches the prediction; ' + App.StdOut);
  finally
    Fx.Free;
  end;
end;
procedure TDLPs2507CycLoaderGateTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2507CycLoaderGateTest.TPs2507CycLoaderGateCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TPs2507CycLoaderGateCheck', [ID_L0, ID_L1, ID_L2, ID_L3]);
  TDUnitX.RegisterTestFixture(TDLPs2507CycLoaderGateTest);

end.
