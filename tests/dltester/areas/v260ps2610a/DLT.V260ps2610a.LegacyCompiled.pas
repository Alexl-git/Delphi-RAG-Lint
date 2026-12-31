unit DLT.V260ps2610a.LegacyCompiled;

/// <summary>Twin of the part of tests\run_legacy_cli_fixtures.ps1 that DLT.T5cs2.LegacyCliFixtures does not hold: the 23 fixtures that compile a tests\fixtures\T*.dpr (IDE forms, settings, caches, config round-trips), the T67 compile-guard control, the run_phase1_e2e smoke run, and the runner's guards (owner plugin settings, test settings key, stray DCUs, attempted count).</summary>
/// <remarks>25 fixtures (23 compiled + T67 + phase1) + 2 registry self-tests + 1 DCU self-test + 3 guards + 1 count = 32 tests. A compiled fixture is judged by the build log first (TPs2610a.CompileFault), then by its program's output and exit code. T67 plants a stale exe, needs that exe to run clean and still needs the guard to report the Error: line; the runner's control passed without a log. The phase1 .bat only echoed what it expected; the twin asserts those expectations, except 'DoBer finds DoBar', which the engine does not do. The DCU guard ignores Win32 / Win64 build output folders, because other twins build there in parallel; the fault it guards against is a DCU beside a source. A changed owner setting is put back value by value and the check still fails. Without RAD Studio the compiled fixtures are SKIPs, as in the runner. Category v260ps2610a.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.V260ps2610a.Common;

type
  /// <summary>run_legacy_cli_fixtures.ps1 twin, the compiled half and the guards.</summary>
  [TestFixture]
  [Category('v260ps2610a')]
  TDLPs2610aLegacyCompiledTest = class
  strict private
    FRec: TC4Rec;
    FTree: TPs2610aTree;
    FRan: Integer;
    procedure CompiledFixtures;
    procedure CompileFailControl;
    procedure Phase1;
    procedure SelfTests;
  public
    /// <summary>Snapshots the guarded state, runs every fixture once in a private copy, then checks the guards.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder and the scratch tree.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per fixture and per guard of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TPs2610aLegacyCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DLT.Process,
  DLT.T4e.Dcc,
  DLT.T4e7.Common,
  DLT.V260ps2610a.Registry;

type
  { What a built fixture program must do: print a line holding OK, print the line OK, print "0 fail", only exit 0, or not be run at all. }
  TJudge = (juOk, juOkLine, juZeroFail, juExit, juCompileOnly);

  TCompiled = record
    Name: string;
    Units: string;
    Switches: string;
    Judge: TJudge;
  end;

const
  LIVE_KEY = 'Software\drag-lint\DelphiPlugin';
  TEST_KEY = 'Software\drag-lint\DelphiPlugin.Test';
  TEST_REG = '-DDRAGLINT_TEST_REGROOT';
  IDE = '-LUdesignide -U"C:\Program Files (x86)\Embarcadero\Studio\37.0\lib\win64\release"';
  PLUGIN = 'delphi-plugin';
  PLUGIN_CORE = PLUGIN + ';core';
  PLUGIN_WIDE = PLUGIN_CORE + ';index;workspace;lint;project;charts;report';
  LINT_CORE = 'lint;core;project';
  FAIL_FIXTURE = 'T67_compile_fail';
  ID_PHASE1 = 'run_phase1_e2e';

  COMPILED: array[0..22] of TCompiled = (
    (Name: 'T28_notifier'; Units: PLUGIN_WIDE; Switches: TEST_REG + ' ' + IDE; Judge: juOk),
    (Name: 'T29_settings'; Units: PLUGIN_CORE; Switches: TEST_REG; Judge: juOk),
    (Name: 'T30_keyboard'; Units: PLUGIN_WIDE; Switches: TEST_REG + ' ' + IDE; Judge: juOk),
    (Name: 'T31_hoverform'; Units: PLUGIN_CORE; Switches: IDE; Judge: juOk),
    (Name: 'T32_completionform'; Units: PLUGIN_CORE; Switches: IDE; Judge: juOk),
    (Name: 'T33_signatureform'; Units: PLUGIN; Switches: IDE; Judge: juOk),
    (Name: 'T34_save_setting'; Units: PLUGIN_CORE; Switches: TEST_REG; Judge: juOk),
    (Name: 'T40_compile_parser'; Units: 'core;diagnostics;preprocess;parser;config;storage;index'; Switches: ''; Judge: juExit),
    (Name: 'T43_refactorform'; Units: PLUGIN_CORE; Switches: IDE; Judge: juExit),
    (Name: 'T47_regcolors'; Units: PLUGIN; Switches: ''; Judge: juOk),
    (Name: 'T48_diag_cache'; Units: PLUGIN; Switches: ''; Judge: juOk),
    (Name: 'T51_structure'; Units: PLUGIN_CORE; Switches: ''; Judge: juOk),
    (Name: 'T54_settings_scan_libraries'; Units: PLUGIN_CORE; Switches: TEST_REG; Judge: juOk),
    (Name: 'T55_codelens_cache'; Units: PLUGIN_CORE; Switches: ''; Judge: juOk),
    (Name: 'T57_usages_form'; Units: PLUGIN + ';' + PS2610A_ENGINE_DIRS; Switches: TEST_REG + ' ' + IDE; Judge: juExit),
    (Name: 'T58_symbolsearch_form'; Units: PLUGIN_CORE; Switches: IDE; Judge: juExit),
    (Name: 'T59_workspace_config'; Units: 'workspace;core'; Switches: ''; Judge: juOk),
    (Name: 'T63_lint_config_roundtrip'; Units: LINT_CORE; Switches: ''; Judge: juZeroFail),
    (Name: 'T64_lint_options_compile'; Units: PLUGIN + ';' + LINT_CORE; Switches: TEST_REG + ' ' + IDE; Judge: juOk),
    (Name: 'T65_profile_apply'; Units: LINT_CORE; Switches: ''; Judge: juZeroFail),
    (Name: 'T66_open_source_path'; Units: PLUGIN; Switches: ''; Judge: juOkLine),
    (Name: 'T68_draglint_uri'; Units: 'core;' + PLUGIN; Switches: ''; Judge: juOkLine),
    (Name: 'T61_hovertracker'; Units: PLUGIN_WIDE; Switches: TEST_REG + ' ' + IDE; Judge: juCompileOnly));

  FIXTURE_COUNT = 25; { COMPILED + T67 + phase1 }
  ID_SELF_COMPARE = 'SELF-TEST: registry comparison (equal=pass, empty=pass, changed value=fail, added value=fail)';
  ID_SELF_RESTORE = 'SELF-TEST: registry restore (exported key: changed+added value undone; absent key: removed again)';
  ID_SELF_DCU = 'SELF-TEST: DCU comparison (a planted DCU is seen, one in a build output folder is not)';
  ID_OWNER = 'owner plugin settings untouched';
  ID_DCU = 'no fixture wrote a DCU under src\';
  ID_TEST_KEY = 'test settings key removed';
  ID_COUNT = 'POSITIVE CONTROL: all fixtures were attempted';

{ path|time|size of every DCU below pDir that is not in a Win32 / Win64 build output folder. }
function DcuSnapshot(const pDir: string): TArray<string>;
begin
  Result:= [];
  for var F: string in TDirectory.GetFiles(pDir, '*.dcu', TSearchOption.soAllDirectories) do
    if not (F.Contains('\Win32\') or F.Contains('\Win64\')) then
      Result:= Result + [Format('%s|%s|%d', [F.Substring(Length(pDir) + 1), FormatDateTime('yyyymmddhhnnsszzz', TFile.GetLastWriteTimeUtc(F), TFormatSettings.Invariant), TFile.GetSize(F)])];
end;

{ Builds and judges one fixture; problems go into pTree. }
procedure RunCompiled(pTree: TPs2610aTree; const pSpec: TCompiled);
begin
  var Fault: string:= TPs2610a.CompileFault(pTree.Compile(pSpec.Name, '-U' + pSpec.Units + ' ' + pSpec.Switches));
  pTree.Need(Fault = '', Fault);
  if (Fault <> '') or (pSpec.Judge = juCompileOnly) then
    Exit;
  var R: TDLProcResult:= pTree.RunProgram(pSpec.Name);
  pTree.Need(R.ExitCode = 0, Format('runtime assertion failed: exit=%d; %s', [R.ExitCode, TT4e7.Tail(R.Both, 6)]));
  case pSpec.Judge of
    juOk: pTree.NeedText(R.StdOut, 'OK', 'did not print OK');
    juOkLine: pTree.Need(TPs2610a.HasLine(R.StdOut, 'OK'), 'no OK line: ' + TT4e7.Tail(R.Both, 6));
    juZeroFail: pTree.NeedText(R.StdOut, '0 fail', 'reported failures');
    juExit, juCompileOnly: ; { the exit code above is the whole verdict; juCompileOnly has already left }
  end;
end;

procedure TDLPs2610aLegacyCompiledTest.CompiledFixtures;
begin
  for var Spec: TCompiled in COMPILED do
  begin
    Inc(FRan);
    if not TT4eDcc.Available then
    begin
      FRec.Add(Spec.Name, True, 'SKIP: rsvars.bat not found - Delphi not installed');
      Continue;
    end;
    FTree.Start;
    RunCompiled(FTree, Spec);
    FRec.Add(Spec.Name, FTree.Problem = '', FTree.Problem);
  end;
end;

procedure TDLPs2610aLegacyCompiledTest.CompileFailControl;
const
  STALE_SOURCE = 'T59_workspace_config'; { any small program that runs clean }
begin
  Inc(FRan);
  if not TT4eDcc.Available then
  begin
    FRec.Add(FAIL_FIXTURE, True, 'SKIP: rsvars.bat not found - Delphi not installed');
    Exit;
  end;
  FTree.Start;
  var Stale: string:= FTree.Fix(STALE_SOURCE + '.exe');
  FTree.Need(TFile.Exists(Stale), 'no exe to plant: ' + STALE_SOURCE);
  if FTree.Problem = '' then
  begin
    TFile.Copy(Stale, FTree.Fix(FAIL_FIXTURE + '.exe'), True);
    var Log: string:= FTree.Compile(FAIL_FIXTURE, '');
    FTree.Need(FTree.RunProgram(FAIL_FIXTURE).ExitCode = 0, 'the planted stale exe did not run clean, so the control proves nothing');
    var Fault: string:= TPs2610a.CompileFault(Log);
    FTree.Need(Fault.Contains('Error:') or Fault.Contains('Fatal:'), 'the guard missed a failed compile: "' + Fault + '"; log: ' + TT4e7.Tail(Log, 6));
  end;
  FRec.Add(FAIL_FIXTURE, FTree.Problem = '', FTree.Problem);
end;

procedure TDLPs2610aLegacyCompiledTest.Phase1;
const
  DB_SMOKE = 'smoke.sqlite';
  DB_KINDS = 'kinds.sqlite';
begin
  Inc(FRan);
  FTree.Start;
  var Index: TProc<string, string, string>:=
    procedure(pFile, pDb, pWant: string)
    begin
      var R: TDLProcResult:= FTree.Engine(['index', FTree.Fix(pFile), '--db', FTree.Fix(pDb)]);
      FTree.Need(R.ExitCode = 0, Format('index %s: exit=%d', [pFile, R.ExitCode]));
      FTree.NeedText(R.Both, pWant, 'index ' + pFile);
    end;
  var Query: TProc<string, string, string>:=
    procedure(pName, pDb, pWant: string)
    begin
      FTree.NeedText(FTree.Engine(['query', '--name', pName, '--db', FTree.Fix(pDb)]).StdOut, pWant, 'query --name ' + pName);
    end;
  var Callers: TProc<string, string, string>:=
    procedure(pName, pDb, pWant: string)
    begin
      FTree.NeedText(FTree.Engine(['query', 'find-callers', '--name', pName, '--db', FTree.Fix(pDb)]).StdOut, pWant, 'find-callers ' + pName);
    end;
  FTree.NeedText(FTree.Engine(['--version']).StdOut, 'drag-lint ', '--version');
  Index('Smoke.pas', DB_SMOKE, '-> 4 symbols');
  Query('TFoo', DB_SMOKE, '1 match(es)');
  Query('DoBar', DB_SMOKE, '1 match(es)');
  FTree.NeedText(FTree.Engine(['query', '--qname', 'Smoke.TFoo.GetBaz', '--db', FTree.Fix(DB_SMOKE)]).StdOut, '1 match(es)', 'query --qname Smoke.TFoo.GetBaz');
  Query('TFo', DB_SMOKE, 'Smoke.TFoo');
  var Miss: TDLProcResult:= FTree.Engine(['query', '--name', 'DoesNotExist', '--db', FTree.Fix(DB_SMOKE)]);
  FTree.NeedText(Miss.StdOut, '0 match(es)', 'query --name DoesNotExist');
  FTree.Need(Miss.ExitCode = 1, Format('query --name DoesNotExist: exit=%d want=1', [Miss.ExitCode]));
  Index('Calls.pas', 'calls.sqlite', ' symbols');
  Callers('Compute', 'calls.sqlite', '3 caller(s)');
  Callers('WriteLn', 'calls.sqlite', '1 caller(s)');
  Index('Kinds.pas', DB_KINDS, ' symbols');
  Query('IShape', DB_KINDS, 'interface    IShape');
  Query('TColor', DB_KINDS, 'enum         TColor');
  Query('TPoint', DB_KINDS, 'record       TPoint');
  Query('FName', DB_KINDS, 'field        FName');
  Query('Name', DB_KINDS, 'Kinds.IShape.Name');
  Query('Name', DB_KINDS, 'Kinds.TShape.Name');
  Query('clBlue', DB_KINDS, 'enum_value   clBlue');
  Index('SmokeForm.dfm', 'dfm.sqlite', '2 refs');
  Query('SmokeForm', 'dfm.sqlite', 'form         SmokeForm');
  Query('btnOK', 'dfm.sqlite', 'component    btnOK');
  Callers('btnOKClick', 'dfm.sqlite', '1 caller(s)');
  var Lint: TDLProcResult:= FTree.Engine(['lint', FTree.Fix('LoopFBN.pas')]);
  FTree.Need(Lint.ExitCode = 1, Format('lint LoopFBN.pas: exit=%d want=1 (findings)', [Lint.ExitCode]));
  FTree.Need(C4Occ(Lint.StdOut, 'field-by-name-in-loop:') = 3, 'lint LoopFBN.pas: want 3 field-by-name-in-loop -- got: ' + TT4e7.Tail(Lint.StdOut, 8));
  FRec.Add(ID_PHASE1, FTree.Problem = '', FTree.Problem);
end;

procedure TDLPs2610aLegacyCompiledTest.SelfTests;
begin
  var Why: string;
  var Compared: Boolean:= TPs2610aReg.SelfTestDiff(Why);
  FRec.Add(ID_SELF_COMPARE, Compared, Why);
  var Restored: Boolean:= TPs2610aReg.SelfTestRestore(Why);
  FRec.Add(ID_SELF_RESTORE, Restored, Why);
  var Dir: string:= TPath.Combine(FTree.Work, 'dcuself');
  TDirectory.CreateDirectory(TPath.Combine(Dir, 'Win64'));
  var Before: Integer:= Length(DcuSnapshot(Dir));
  TFile.WriteAllText(TPath.Combine(Dir, 'Win64\Built.dcu'), 'x');
  var Ignored: Integer:= Length(DcuSnapshot(Dir));
  TFile.WriteAllText(TPath.Combine(Dir, 'Stray.dcu'), 'x');
  var Seen: Integer:= Length(DcuSnapshot(Dir));
  FRec.Add(ID_SELF_DCU, (Before = 0) and (Ignored = 0) and (Seen = 1), Format('before=%d buildOutput=%d stray=%d', [Before, Ignored, Seen]));
end;

procedure TDLPs2610aLegacyCompiledTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FTree:= TPs2610aTree.Create('ps2610aleg');
  SelfTests;
  var Src: string:= TPs2610a.Root('src');
  var Owner: TPs2610aRegKey:= TPs2610aReg.Read(LIVE_KEY);
  var Dcus: TArray<string>:= DcuSnapshot(Src);

  CompiledFixtures;
  CompileFailControl;
  Phase1;

  var Changed: TArray<string>:= TPs2610aReg.Diff(Owner, TPs2610aReg.Read(LIVE_KEY));
  if Length(Changed) > 0 then
  begin
    TPs2610aReg.Restore(LIVE_KEY, Owner);
    Changed:= Changed + [Format('RESTORED, %d difference(s) remain', [Length(TPs2610aReg.Diff(Owner, TPs2610aReg.Read(LIVE_KEY)))])];
  end;
  FRec.Add(ID_OWNER, Length(Changed) = 0, string.Join('; ', Changed));
  var Stray: TArray<string>:= TPs2610aReg.DiffLines(Dcus, DcuSnapshot(Src));
  FRec.Add(ID_DCU, Length(Stray) = 0, string.Join('; ', Stray));
  RegDeleteKey(HKEY_CURRENT_USER, TEST_KEY); { values only: fails when it has subkeys }
  FRec.Add(ID_TEST_KEY, not TPs2610aReg.Read(TEST_KEY).Existed, 'HKCU\' + TEST_KEY + ' is still there');
  FRec.Add(ID_COUNT, FRan = FIXTURE_COUNT, Format('attempted=%d want=%d', [FRan, FIXTURE_COUNT]));
end;

procedure TDLPs2610aLegacyCompiledTest.TearDownFixture;
begin
  FTree.Free;
  FRec.Free;
end;

procedure TDLPs2610aLegacyCompiledTest.TPs2610aLegacyCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function AllIds: TArray<string>;
begin
  Result:= [ID_SELF_COMPARE, ID_SELF_RESTORE, ID_SELF_DCU];
  for var C: TCompiled in COMPILED do
    Result:= Result + [C.Name];
  Result:= Result + [FAIL_FIXTURE, ID_PHASE1, ID_OWNER, ID_DCU, ID_TEST_KEY, ID_COUNT];
end;

initialization
  TC4Registry.Add('TPs2610aLegacyCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLPs2610aLegacyCompiledTest);

end.
