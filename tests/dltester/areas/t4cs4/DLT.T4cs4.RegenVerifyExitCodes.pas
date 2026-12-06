unit DLT.T4cs4.RegenVerifyExitCodes;

/// <summary>Twin of run_regen_verify_exit_codes.ps1 (lane FIX165 item 1): `repo regen-verify` never dies uncaught. A missing or unreachable --source / --target is exit 2 with a reason on stderr and no FATAL (the --help contract: 0 equal, 1 findings, 2 refused or error); controls: the same database named twice and a stale plan directory are still exit 2 with their own reasons.</summary>
/// <remarks>7 runner checks -> 7 tests, 1:1. The databases named do not exist; the plan is built from the schema-8 fixture DDL with `repo init` / `seed-fb --ddl` / `regen-plan` in a scratch repo. The twin builds the runner's PRIVATE embedded Firebird 4 (client + engine13 copied from the installed Firebird 4 into the scratch folder, Providers = Engine13: local files only, no server) and points FIREBIRD at it for the children; no Firebird 4 installed = every test passes with a SKIP message (the runner's exit 77). Spawned engine. Category t4cs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_regen_verify_exit_codes.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs4')]
  TDLT4cs4RegenVerifyExitCodesTest = class
  strict private
    FRec: TC4Rec;
    FSkip: Boolean;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1RegenVerifyCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.Process,
  DLT.Paths,
  DLT.T3s1.Common;

const
  ID_INIT = 'repo init exits 0';
  ID_SEED = 'seed-fb --ddl exits 0';
  ID_PLAN = 'regen-plan exits 0';
  ID_MISSING = 'missing databases: exit 2';
  ID_REASON = 'missing databases: a reason, no FATAL';
  ID_SAME = 'missing source and target named alike: exit 2, no FATAL';
  ID_STALE = 'control: a stale plan directory is exit 2 with its own reason';
  FB_HOMES: array[0..1] of string = ('C:\Firebird\Firebird_4_0', 'C:\Program Files\Firebird\Firebird_4_0');  // dl:ok hardcoded-absolute-path@2ea9 -- REVIEWED 2026-12-06 DTEST4C: the install folders of Firebird 4 the runner New-FirebirdEmbed probes (a stand-in is copied from there into the scratch folder; nothing is written to them)
  FB_FILES: array[0..4] of string = ('fbclient.dll', 'firebird.msg', 'ib_util.dll', 'plugins.conf', 'isql.exe');

/// <summary>The runner's New-FirebirdEmbed.</summary>
/// <returns>The folder; '' when no Firebird 4 is installed.</returns>
function NewFirebirdEmbed(const pTarget: string): string;
begin
  Result:= '';
  var Src: string:= '';
  for var H: string in FB_HOMES do
    if (Src = '') and TFile.Exists(TPath.Combine(H, 'plugins\engine13.dll')) then
      Src:= H;
  if Src = '' then
    Exit;
  for var D: string in [pTarget, pTarget + '\plugins', pTarget + '\intl', pTarget + '\tzdata'] do
    TDirectory.CreateDirectory(D);
  for var N: string in FB_FILES do
    TFile.Copy(TPath.Combine(Src, N), TPath.Combine(pTarget, N), True);
  for var F: string in TDirectory.GetFiles(Src) do
    if TPath.GetFileName(F).StartsWith('icu', True) or TPath.GetFileName(F).StartsWith('msvcp', True)
      or TPath.GetFileName(F).StartsWith('vcruntime', True) or TPath.GetFileName(F).StartsWith('zlib', True) then
      TFile.Copy(F, TPath.Combine(pTarget, TPath.GetFileName(F)), True);
  TFile.Copy(TPath.Combine(Src, 'plugins\engine13.dll'), TPath.Combine(pTarget, 'plugins\engine13.dll'), True);
  TDirectory.Copy(TPath.Combine(Src, 'intl'), TPath.Combine(pTarget, 'intl'));
  TDirectory.Copy(TPath.Combine(Src, 'tzdata'), TPath.Combine(pTarget, 'tzdata'));
  TFile.WriteAllText(TPath.Combine(pTarget, 'firebird.conf'), 'Providers = Engine13'#13#10'ServerMode = Super'#13#10'DefaultDbCachePages = 256'#13#10, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(pTarget, 'databases.conf'), '', TEncoding.ASCII);
  Result:= pTarget;
end;

procedure TDLT4cs4RegenVerifyExitCodesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Saved: string:= GetEnvironmentVariable('FIREBIRD');
  var Fx: TC4Fx:= TC4Fx.Create('t4cs4regenverify');
  try
    var Embed: string:= NewFirebirdEmbed(Fx.P('fb'));
    FSkip:= Embed = '';
    if FSkip then
      Exit;
    SetEnvironmentVariable('FIREBIRD', PChar(Embed));
    var Ddl: string:= TDLPaths.Repo('tests\fieldrepo\regen\verify\source-ddl.sql');
    var Repo: string:= Fx.P('r.sqlite');
    var Plan: string:= Fx.P('plan');
    var R: TDLProcResult:= TT3.Go(Fx, ['repo', 'init', '--repo', Repo]);
    FRec.Add(ID_INIT, R.ExitCode = 0, R.Both);
    R:= TT3.Go(Fx, ['repo', 'seed-fb', '--repo', Repo, '--ddl', Ddl, '--apply']);
    FRec.Add(ID_SEED, R.ExitCode = 0, R.Both);
    R:= TT3.Go(Fx, ['repo', 'regen-plan', '--repo', Repo, '--output', Plan]);
    FRec.Add(ID_PLAN, R.ExitCode = 0, R.Both);
    var A: string:= 'Database=' + Fx.P('a.fdb') + ';User_Name=SYSDBA;Password=masterkey';  // dl:ok hardcoded-connection-string@ff2a -- REVIEWED 2026-12-06 DTEST4C: fixture argument text the runner passes to a refusal check (the engine must refuse it; no database exists at that path)
    var B: string:= 'Database=' + Fx.P('b.fdb') + ';User_Name=SYSDBA;Password=masterkey';  // dl:ok hardcoded-connection-string@7c7f -- REVIEWED 2026-12-06 DTEST4C: fixture argument text the runner passes to a refusal check (the engine must refuse it; no database exists at that path)
    var V: TDLProcResult:= TT3.Go(Fx, ['repo', 'regen-verify', '--plan-dir', Plan, '--source', A, '--target', B]);
    FRec.Add(ID_MISSING, V.ExitCode = 2, '(got ' + IntToStr(V.ExitCode) + ')');
    FRec.Add(ID_REASON, C4Rx(V.Both, 'repo regen-verify:') and not C4Rx(V.Both, 'FATAL'), V.Both);
    var Same: TDLProcResult:= TT3.Go(Fx, ['repo', 'regen-verify', '--plan-dir', Plan, '--source', A, '--target', A]);
    FRec.Add(ID_SAME, (Same.ExitCode = 2) and not C4Rx(Same.Both, 'FATAL'), Same.Both);
    var Stale: TDLProcResult:= TT3.Go(Fx, ['repo', 'regen-verify', '--plan-dir', Fx.P('nope'), '--source', A, '--target', B]);
    FRec.Add(ID_STALE, (Stale.ExitCode = 2) and C4Rx(Stale.Both, 'plan hash'), Stale.Both);
  finally
    if Saved = '' then
      SetEnvironmentVariable('FIREBIRD', nil)
    else
      SetEnvironmentVariable('FIREBIRD', PChar(Saved));
    Fx.Free;
  end;
end;

procedure TDLT4cs4RegenVerifyExitCodesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs4RegenVerifyExitCodesTest.T1RegenVerifyCheck(const pId: string);
begin
  if FSkip then
    Assert.Pass('SKIP: no Firebird 4 client on this machine (the runner exits 77)')
  else
    FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RegenVerifyCheck', [ID_INIT, ID_SEED, ID_PLAN, ID_MISSING, ID_REASON, ID_SAME, ID_STALE]);
  TDUnitX.RegisterTestFixture(TDLT4cs4RegenVerifyExitCodesTest);

end.
