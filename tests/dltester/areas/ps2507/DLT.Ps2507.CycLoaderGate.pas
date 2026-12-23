unit DLT.Ps2507.CycLoaderGate;

/// <summary>Twin of run_v1511_CYC_loader_gate.ps1 (v1511 CYC, T06): acceptance on a real application -- `cycles --fix --hub-surface --apply` on a COPY of the Loader2019 sources (the I10 proof tree, a 78-unit hub group) goes through the compile gate.</summary>
/// <remarks>Same checks as the runner, one test each (4): l0 dry run (--no-compile) plans the 78-unit Loader2019.Main group with R3, 76 spokes, the group breaks, mechanical; l1 --apply exits 0 with build 1 and build 2 on stderr; l2 `Applied: N file(s) written, 1 new; compile ok` and the new Loader2019.Main.Hub.pas exists; l3 the re-indexed cycles output matches the prediction. Inputs are the runner's parameters as environment variables: engine = TDLPaths.EngineExe, DL_PS2507_CYC_LOADER = the pristine Loader copy (default the I10 lane's, as the runner), DL_PS2507_CYC_LIBDB = a platform library COPY (never the real library: TT4fDb.Guard refuses it); RAD Studio rsvars.bat must exist. A missing input SKIPs every check, as the runner exits 0 with SKIP. A run takes about 5 minutes (two full builds).
/// The Loader environment workarounds are the runner's (Custom_Styles emptied in the COPY's .dproj, DCC_Namespace / DCC_UnitSearchPath through an --rsvars wrapper, the output folders made; no source file touched). Category ps2507.</remarks>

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
  DLT.Process,
  DLT.Paths,
  DLT.T4f.Common;

const
  ID_L0 = 'l0';
  ID_L1 = 'l1';
  ID_L2 = 'l2';
  ID_L3 = 'l3';
  ENV_LOADER = 'DL_PS2507_CYC_LOADER';
  ENV_LIBDB = 'DL_PS2507_CYC_LIBDB';
  DEFAULT_LOADER = 'C:\TEMP\claude\lanes\v151\I10\loader-base';
  RSVARS = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat';
  DCC_NAMESPACE = 'set DCC_Namespace=System.Win;Vcl.Imaging;Vcl.Touch;Vcl.Samples;Vcl.Shell;Web;Soap;Xml;Bde;Data.Win;Xml.Win';
  DCC_UNIT_PATH = 'set DCC_UnitSearchPath=C:\Projects\spring4d\Source';
  APPLY_TIMEOUT_MS = 2_700_000;
  INDEX_TIMEOUT_MS = 1_200_000;
  BUILD_TIMEOUT_S = '1800';
  GROUP_RX = '## Group \d+ \(78 units\): hub-surface recipe R3';
  APPLIED_RX = 'Applied: \d+ file\(s\) written, 1 new; compile ok';
  VERIFIED = 'Verified: the re-indexed `cycles` output matches the prediction';

/// <summary>Prepares the Loader COPY the way the runner does: copy, empty Custom_Styles, make the output folders, write the rsvars wrapper.</summary>
/// <param name="pSrc">Pristine Loader folder.</param>
/// <param name="pWork">Scratch folder.</param>
/// <param name="pRoot">The copy's root.</param>
/// <param name="pWrap">The rsvars wrapper .bat.</param>
procedure PrepareLoader(const pSrc, pWork: string; out pRoot, pWrap: string);
begin
  pRoot:= TPath.Combine(pWork, 'loader');
  TDirectory.Copy(pSrc, pRoot);
  var Dproj: string:= TPath.Combine(pRoot, 'Loader2025.dproj');
  var Text: string:= TFile.ReadAllText(Dproj);
  var Cleaned: string:= TRegEx.Replace(Text, '(?s)<Custom_Styles>.*?</Custom_Styles>', '<Custom_Styles></Custom_Styles>');
  TFile.WriteAllText(Dproj, Cleaned, TUTF8Encoding.Create(True));
  for var D: string in ['DOC', 'DCU', 'EXE'] do
    TDirectory.CreateDirectory(TPath.Combine(pRoot, 'Win32\Debug\' + D));
  pWrap:= TPath.Combine(pWork, 'rsvars-loader.bat');
  TFile.WriteAllText(pWrap, '@echo off'#13#10'call "' + RSVARS + '"'#13#10 + DCC_NAMESPACE + #13#10 + DCC_UNIT_PATH + #13#10, TEncoding.ASCII);
end;

procedure TDLPs2507CycLoaderGateTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Loader: string:= GetEnvironmentVariable(ENV_LOADER);
  if Loader = '' then
    Loader:= DEFAULT_LOADER;
  var LibDb: string:= GetEnvironmentVariable(ENV_LIBDB);
  var Why: string:= '';
  if not TFile.Exists(RSVARS) then
    Why:= 'no rsvars.bat (' + RSVARS + ')'
  else if not TFile.Exists(TPath.Combine(Loader, 'Loader2025.dproj')) then
    Why:= 'no Loader copy at ' + Loader
  else if (LibDb = '') or not TFile.Exists(LibDb) then
    Why:= 'set ' + ENV_LIBDB + ' to a COPY of library-Win32.sqlite'
  else if TDLPaths.EngineExe = '' then
    Why:= 'no engine exe';
  if Why <> '' then
  begin
    for var Id: string in [ID_L0, ID_L1, ID_L2, ID_L3] do
      FRec.Add(Id, True, 'SKIP: ' + Why);
    Exit;
  end;
  TT4fDb.Guard(LibDb);
  var Fx: TC4Fx:= TC4Fx.Create('ps2507cyc');
  try
    var Eng: string:= TDLPaths.EngineExe;
    var Root, Wrap: string;
    PrepareLoader(Loader, Fx.Work, Root, Wrap);
    var Dproj: string:= TPath.Combine(Root, 'Loader2025.dproj');
    var Db: string:= Fx.P('loader.sqlite');
    TDLProcess.Run(Eng, ['index', '--project', Dproj, '--db', Db, '--library-db', LibDb], Fx.Work, INDEX_TIMEOUT_MS);
    var Common: TArray<string>:= ['cycles', '--fix', '--hub-surface', '--project', Dproj, '--db', Db, '--library-db', LibDb,
      '--platform', 'win32', '--unit', 'Loader2019.Main'];
    var Dry: TDLProcResult:= TDLProcess.Run(Eng, Common + ['--no-compile', '--format', 'text'], Fx.Work, APPLY_TIMEOUT_MS);
    var App: TDLProcResult:= TDLProcess.Run(Eng, Common + ['--apply', '--rsvars', Wrap, '--build-timeout', BUILD_TIMEOUT_S, '--format', 'text'], Fx.Work, APPLY_TIMEOUT_MS);
    FRec.Add(ID_L0, (Dry.ExitCode = 0) and TRegEx.IsMatch(Dry.StdOut, GROUP_RX) and Dry.StdOut.Contains('- spokes: 76 rewritten')
      and Dry.StdOut.Contains('- prediction: the group breaks') and Dry.StdOut.Contains('Verdict: mechanical'),
      'l0 dry run: R3 plans the 78-unit group, 76 spokes, the group breaks, mechanical; exit=' + IntToStr(Dry.ExitCode) + ' ' + Dry.StdOut);
    FRec.Add(ID_L1, (App.ExitCode = 0) and App.StdErr.Contains('baseline build -- started') and App.StdErr.Contains('build after the edit -- started'),
      'l1 --apply: exit 0, build 1 and build 2 both ran; exit=' + IntToStr(App.ExitCode) + ' out=' + App.StdOut + ' err=' + App.StdErr);
    FRec.Add(ID_L2, TRegEx.IsMatch(App.StdOut, APPLIED_RX) and TFile.Exists(TPath.Combine(Root, 'Loader2019.Main.Hub.pas')),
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
