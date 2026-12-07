unit DLT.T3s8.V152BkTooling2b;

/// <summary>PARTIAL twin of run_v152_BK-TOOLING2B.ps1 (lane BK-TOOLING2B, 1.52), the manifest-writer half M0-M8: settings.ignoreLocalConfig (B28) survives EVERY manifest write path of DRagLint.Index.ManifestWrite: register-project --apply (AppendSectionToText), manifest migrate --apply (RebasedManifestText) and migrate-dbs --apply (TManifestIO.SaveEdits). Each path is checked twice: the KEY is still in the written text and its EFFECT still holds (an engine run from a folder with a .drag-lint.json loads no defaults); M0 is the positive control (the same engine without the key DOES load them).</summary>
/// <remarks>9 of the runner's 14 checks -> 9 tests (M0-M8, ids = the runner's Check names). NOT twinned, they stay in the runner: P1 control, P1, P2 control and P2 (they parse every PowerShell runner with the PowerShell AST and run powershell.exe 5.1 -File: the subject is PowerShell script structure) and X1 (it only runs another PowerShell runner, run_exception_unit_writer.ps1, and reads its exit code). Every engine call is a SPAWNED engine (TDLProcess); the engine copies of the runner's New-Engine (drag-lint.exe, the DLLs, castlib files and the rules folder, plus the given drag-lint.json) live in the scratch folder; APPDATA, LOCALAPPDATA, DRAGLINT_LAYOUT and DRAGLINT_MANIFEST are set for each call only and restored. Category t3s8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_BK-TOOLING2B.ps1 twin (M0-M8).</summary>
  [TestFixture]
  [Category('t3s8')]
  TDLT3s8V152BkTooling2bTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the M section once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the M section.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V152BkTooling2bCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T3s8.Common;

const
  ID_M0 = 'M0 CONTROL an engine WITHOUT the key loads the CWD .drag-lint.json';
  ID_M1 = 'M1 register-project engine honours the key before the write';
  ID_M2 = 'M2 register-project --apply wrote the new section';
  ID_M3 = 'M3 register-project --apply kept settings.ignoreLocalConfig=true in the text';
  ID_M4 = 'M4 register-project: the key still takes EFFECT after the write';
  ID_M5 = 'M5 manifest migrate --apply wrote the roaming file and kept settings.ignoreLocalConfig=true';
  ID_M6 = 'M6 manifest migrate: the key still takes EFFECT from the roaming file (exe-side file renamed away)';
  ID_M7 = 'M7 migrate-dbs --apply took the SaveEdits path (DB moved, section "db" key gone)';
  ID_M8 = 'M8 migrate-dbs --apply (SaveEdits) kept settings.ignoreLocalConfig=true in the text';
  SPAWN_MS = 180000;

type
  /// <summary>The fixture folders of the runner (fake APPDATA / LOCALAPPDATA, the cwd holding a .drag-lint.json).</summary>
  TBk = record
    Fx: TC4Fx;
    Roam: string;
    Local: string;
    Cwd: string;
    SrcDir: string;
  end;

  /// <summary>One engine call: exit code and merged output.</summary>
  TRun = record
    Rc: Integer;
    Out: string;
  end;

/// <summary>The runner's New-Engine: a private engine copy (exe, dll, castlib, rules) with an optional drag-lint.json beside it.</summary>
/// <returns>The path of the copy's drag-lint.exe.</returns>
function NewEngine(const pB: TBk; const pName, pManifest: string): string;
begin
  var D: string:= pB.Fx.P(pName);
  TDirectory.CreateDirectory(D);
  for var F: string in TDirectory.GetFiles(pB.SrcDir) do
    if (SameText(ExtractFileName(F), 'drag-lint.exe') or TRegEx.IsMatch(F, '\.(dll|castlib)$', [roIgnoreCase])) and not TRegEx.IsMatch(F, '\.bak', [roIgnoreCase]) then
      TFile.Copy(F, TPath.Combine(D, ExtractFileName(F)), True);
  if TDirectory.Exists(TPath.Combine(pB.SrcDir, 'rules')) then
    TDirectory.Copy(TPath.Combine(pB.SrcDir, 'rules'), TPath.Combine(D, 'rules'));
  if pManifest <> '' then
    TFile.WriteAllText(TPath.Combine(D, 'drag-lint.json'), pManifest, TEncoding.ASCII);
  Result:= TPath.Combine(D, 'drag-lint.exe');
end;

/// <summary>The runner's Invoke-Engine: APPDATA / LOCALAPPDATA at the fake folders, DRAGLINT_LAYOUT / DRAGLINT_MANIFEST cleared (DRAGLINT_LAYOUT = v2 when pV2), run in the cwd, everything restored.</summary>
function Invoke(const pB: TBk; const pExe: string; const pArgs: array of string; pV2: Boolean): TRun;
begin
  var OldRoam: string:= TT3s8.SwapEnv('APPDATA', pB.Roam);
  var OldLocal: string:= TT3s8.SwapEnv('LOCALAPPDATA', pB.Local);
  var OldLayout: string:= TT3s8.SwapEnv('DRAGLINT_LAYOUT', (if pV2 then 'v2' else #0));
  var OldManifest: string:= TT3s8.SwapEnv('DRAGLINT_MANIFEST', #0);
  try
    var R: TDLProcResult:= TDLProcess.Run(pExe, pArgs, pB.Cwd, SPAWN_MS);
    Result.Rc:= R.ExitCode;
    Result.Out:= R.Both;
  finally
    TT3s8.SwapEnv('APPDATA', OldRoam);
    TT3s8.SwapEnv('LOCALAPPDATA', OldLocal);
    TT3s8.SwapEnv('DRAGLINT_LAYOUT', OldLayout);
    TT3s8.SwapEnv('DRAGLINT_MANIFEST', OldManifest);
  end;
end;

/// <summary>The runner's Get-Ignore: settings.ignoreLocalConfig of a manifest file as text ('True' / 'False' / '' / 'unparsable').</summary>
function GetIgnore(const pPath: string): string;
begin
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(pPath));
  try
    if Doc = nil then
      Exit('unparsable');
    var V: TJSONValue:= Doc.FindValue('settings.ignoreLocalConfig');
    Result:= (if V is TJSONBool then BoolToStr(TJSONBool(V).AsBoolean, True) else (if V = nil then '' else V.Value));
  finally
    Doc.Free;
  end;
end;

/// <summary>The runner's Test-NoDefaults: `--version` prints no 'loaded defaults from' line (the cwd .drag-lint.json was ignored).</summary>
function NoDefaults(const pB: TBk; const pExe: string; pV2: Boolean): Boolean;
begin
  Result:= not C4Rx(Invoke(pB, pExe, ['--version'], pV2).Out, 'loaded defaults from');
end;

/// <summary>M0-M8.</summary>
procedure RunChecks(pRec: TC4Rec; const pB: TBk);
begin
  var Ctl: string:= NewEngine(pB, 'eng-ctl', '{"settings":{},"indexes":{"sections":[]}}');
  pRec.Add(ID_M0, not NoDefaults(pB, Ctl, False), '');

  // register-project --apply -> AppendSectionToText
  var Reg: string:= NewEngine(pB, 'eng-reg', '{"settings":{"ignoreLocalConfig":true,"defaultPlatform":"Win32"},"indexes":{"sections":[{"name":"Other","include":["C:\\nowhere\\Other.dproj"]}]}}');
  var ProjDir: string:= pB.Fx.P('proj');
  TDirectory.CreateDirectory(ProjDir);
  var Proj: string:= TPath.Combine(ProjDir, 'RegP.dproj');
  TFile.WriteAllText(Proj, '<Project/>', TEncoding.ASCII);
  pRec.Add(ID_M1, NoDefaults(pB, Reg, False), '');
  var R: TRun:= Invoke(pB, Reg, ['register-project', Proj, '--apply'], False);
  var RegFile: string:= TPath.Combine(ExtractFilePath(Reg), 'drag-lint.json');
  var RegText: string:= TFile.ReadAllText(RegFile);
  pRec.Add(ID_M2, (R.Rc = 0) and RegText.Contains('"RegP"'), Format('rc=%d %s', [R.Rc, R.Out]));
  pRec.Add(ID_M3, GetIgnore(RegFile) = 'True', RegText);
  pRec.Add(ID_M4, NoDefaults(pB, Reg, False), '');

  // manifest migrate --apply -> RebasedManifestText
  var Mig: string:= NewEngine(pB, 'eng-mig', '{"settings":{"ignoreLocalConfig":true},"indexes":{"sections":[{"name":"SecM","include":["src"]}]}}');
  TDirectory.CreateDirectory(TPath.Combine(ExtractFilePath(Mig), 'src'));
  R:= Invoke(pB, Mig, ['manifest', 'migrate', '--apply', '--json'], True);
  var RoamFile: string:= TPath.Combine(pB.Roam, 'drag-lint\drag-lint.json');
  pRec.Add(ID_M5, (R.Rc = 0) and TFile.Exists(RoamFile) and (GetIgnore(RoamFile) = 'True'), Format('rc=%d %s', [R.Rc, R.Out]));
  pRec.Add(ID_M6, not TFile.Exists(TPath.Combine(ExtractFilePath(Mig), 'drag-lint.json')) and NoDefaults(pB, Mig, True), '');

  // migrate-dbs --apply -> TManifestIO.SaveEdits (the Config / migrate-dbs save path)
  var MdDir: string:= pB.Fx.P('mdb');
  TDirectory.CreateDirectory(TPath.Combine(MdDir, 'proj'));
  TDirectory.CreateDirectory(TPath.Combine(MdDir, 'elsewhere'));
  TFile.WriteAllText(TPath.Combine(MdDir, 'proj\App.dpr'), 'program App;'#13#10'begin'#13#10'end.'#13#10, TEncoding.ASCII);
  var NewDb: string:= TPath.Combine(MdDir, 'proj\_D-RAG\App.sqlite');
  Invoke(pB, TT3.Exe, ['index', '--project', TPath.Combine(MdDir, 'proj\App.dpr'), '--db', TPath.Combine(MdDir, 'elsewhere\App.sqlite')], False);
  var Esc: string:= MdDir.Replace('\', '\\');
  var MdCfg: string:= TPath.Combine(MdDir, 'm.json');
  TFile.WriteAllText(MdCfg, '{"settings":{"ignoreLocalConfig":true},"indexes":{"sections":[{"name":"App","include":["' + Esc + '\\proj\\App.dpr"],"db":"' + Esc + '\\elsewhere\\App.sqlite"}]}}', TEncoding.ASCII);  // dl:ok hardcoded-absolute-path@dda9 -- REVIEWED 2026-12-06 DTEST3: fixture text or an installed Firebird 4 the runner copies files FROM (read only); nothing is written to that path
  R:= Invoke(pB, TT3.Exe, ['migrate-dbs', '--config', MdCfg, '--apply'], False);
  var MdText: string:= TFile.ReadAllText(MdCfg);
  pRec.Add(ID_M7, (R.Rc = 0) and TFile.Exists(NewDb) and not MdText.Contains('"db"'), Format('rc=%d %s %s', [R.Rc, R.Out, MdText]));
  pRec.Add(ID_M8, GetIgnore(MdCfg) = 'True', MdText);
end;

procedure TDLT3s8V152BkTooling2bTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var B: TBk;
  B.Fx:= TC4Fx.Create('t3s8bktool');
  try
    B.SrcDir:= ExtractFilePath(TT3.Exe);
    B.Roam:= B.Fx.P('roam');
    B.Local:= B.Fx.P('local');
    B.Cwd:= B.Fx.P('cwd');
    TDirectory.CreateDirectory(B.Roam);
    TDirectory.CreateDirectory(B.Local);
    TDirectory.CreateDirectory(B.Cwd);
    TFile.WriteAllText(TPath.Combine(B.Cwd, '.drag-lint.json'), '{"rule":"magic-literal"}', TEncoding.ASCII);
    RunChecks(FRec, B);
  finally
    B.Fx.Free;
  end;
end;

procedure TDLT3s8V152BkTooling2bTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s8V152BkTooling2bTest.T1V152BkTooling2bCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V152BkTooling2bCheck', [ID_M0, ID_M1, ID_M2, ID_M3, ID_M4, ID_M5, ID_M6, ID_M7, ID_M8]);
  TDUnitX.RegisterTestFixture(TDLT3s8V152BkTooling2bTest);

end.
